import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/suite/copias_suite.dart';

void main() {
  test('el nombre sigue el patrón que acepta el proveedor de la suite', () {
    expect(
      nombreDeCopia(DateTime.utc(2026, 12, 22, 9, 5, 7)),
      'nb.books-20261222T090507Z.nbexport',
    );
  });

  test(
    'crea una copia al día, legible, y conserva solo las tres últimas',
    () async {
      final Directory base = Directory.systemTemp.createTempSync('nbb-copias');
      final AppDatabase db = AppDatabase(NativeDatabase.memory());
      await copiaAutomaticaSiToca(db, base: base);
      final Directory dir = Directory('${base.path}/copias');
      expect(copiasEn(dir), hasLength(1));
      expect(copiasEn(dir).single.lengthSync(), greaterThan(0));
      // Mismo día: no toca otra.
      await copiaAutomaticaSiToca(db, base: base);
      expect(copiasEn(dir), hasLength(1));
      for (int i = 1; i <= 4; i++) {
        File(
          '${dir.path}/${nombreDeCopia(DateTime.utc(2020, 1, i))}',
        ).writeAsStringSync('x');
      }
      rotarCopias(dir);
      expect(copiasEn(dir), hasLength(copiasConservadas));
      File('${dir.path}/otra.txt').writeAsStringSync('x');
      expect(copiasEn(dir), hasLength(copiasConservadas));
      await db.close();
      base.deleteSync(recursive: true);
    },
  );

  group('recuperar', () {
    const String donde =
        '{"href":"c1.xhtml","type":"application/xhtml+xml","locations":{"totalProgression":0.2}}';
    late Directory base;
    late AppDatabase db;

    setUp(() {
      base = Directory.systemTemp.createTempSync('nbb-recuperar');
      db = AppDatabase(NativeDatabase(File('${base.path}/a.sqlite')));
    });
    tearDown(() async {
      await db.close();
      base.deleteSync(recursive: true);
    });

    Future<void> libro(String id) => db
        .into(db.ediciones)
        .insert(
          EdicionesCompanion.insert(
            id: id,
            titulo: id,
            tipo: 'epub',
            origen: const Value<String>('telefono'),
            anadidaEn: '2026-12-01T00:00:00Z',
          ),
        );
    Future<void> nota(String id, String libro, String texto) => db
        .into(db.anotaciones)
        .insert(
          AnotacionesCompanion.insert(
            id: id,
            edicion: libro,
            tipo: 'note',
            texto: Value<String?>(texto),
            locator: donde,
            creadaEn: '2026-12-01T00:00:00Z',
          ),
        );

    test('trae lo que falta y no pisa ni resucita nada', () async {
      await libro('x');
      await libro('y');
      await nota('n1', 'x', 'antes');
      await nota('n2', 'x', 'se quita');
      await nota('n3', 'x', 'se pierde');
      await nota('n4', 'y', 'de un libro que se va');
      final File copia = await hacerCopia(db, Directory('${base.path}/copias'));

      await db.customStatement(
        "UPDATE anotaciones SET texto = 'ahora' WHERE id = 'n1'",
      );
      await db.darDeBaja('n2');
      await db.customStatement("DELETE FROM anotaciones WHERE id = 'n3'");
      await db.olvidarEdicion('y');

      Recuperado r = await recuperarDeCopia(db, copia);
      expect(r, (cosas: 1, librosQueFaltan: 1));
      final Map<String, Anotacion> hay = <String, Anotacion>{
        for (final Anotacion a in await db.select(db.anotaciones).get())
          a.id: a,
      };
      expect(hay.keys.toSet(), <String>{'n1', 'n2', 'n3'});
      expect(hay['n1']!.texto, 'ahora');
      expect(hay['n2']!.bajaEn, isNotNull);

      // Con el libro otra vez en el teléfono, repetir trae lo suyo; y otra vez, nada.
      await libro('y');
      r = await recuperarDeCopia(db, copia);
      expect(r, (cosas: 1, librosQueFaltan: 0));
      r = await recuperarDeCopia(db, copia);
      expect(r, (cosas: 0, librosQueFaltan: 0));
    });

    test('lo que no es una copia no toca nada y se puede seguir', () async {
      await libro('x');
      final File texto = File('${base.path}/t.nbexport')
        ..writeAsStringSync('esto no es una base');
      await expectLater(
        recuperarDeCopia(db, texto),
        throwsA(isA<CopiaIlegible>()),
      );
      final File rota = File('${base.path}/r.nbexport')
        ..writeAsBytesSync(<int>[
          ...'SQLite format 3\u0000'.codeUnits,
          ...List<int>.filled(4096, 7),
        ]);
      await expectLater(
        recuperarDeCopia(db, rota),
        throwsA(isA<CopiaIlegible>()),
      );
      final AppDatabase otra = AppDatabase(
        NativeDatabase(File('${base.path}/futura.sqlite')),
      );
      await otra.customStatement('PRAGMA user_version = 99');
      await otra.close();
      await expectLater(
        recuperarDeCopia(db, File('${base.path}/futura.sqlite')),
        throwsA(isA<CopiaIlegible>()),
      );
      expect(await db.select(db.ediciones).get(), hasLength(1));
      final File buena = await hacerCopia(db, Directory('${base.path}/copias'));
      expect((await recuperarDeCopia(db, buena)).cosas, 0);
      expect(
        fechaDeCopia(buena).difference(DateTime.now()).inMinutes.abs(),
        lessThan(2),
      );
    });
  });
}
