import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/sync/data/sync_repository.dart';

import '../../support/pc_falso.dart';

const Map<String, dynamic> _nada = <String, dynamic>{
  'cambios': <dynamic>[],
  'hay_mas': false,
  'siguiente': 0,
  'version_actual': 0,
};

void main() {
  late AppDatabase db;
  late PcFalso pc;
  late SyncRepository repo;
  late Directory dir;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    pc = PcFalso(manifiesto: _nada);
    dir = Directory.systemTemp.createTempSync('nb-tarjetas');
    repo = SyncRepository(
      db: db,
      dioFor: (_) => pc.dio(),
      carpetaDeLibros: dir,
      carpetaDePortadas: dir,
    );
    for (final (String id, String origen) in <(String, String)>[
      ('del-pc', 'pc'),
      ('propio', 'telefono'),
    ]) {
      await db
          .into(db.ediciones)
          .insert(
            EdicionesCompanion.insert(
              id: id,
              titulo: id,
              tipo: 'application/epub+zip',
              anadidaEn: '2026-01-01T00:00:00Z',
              origen: Value<String>(origen),
            ),
          );
    }
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<Tarjeta> escribir(
    String id,
    String edicion, {
    String? opciones,
  }) async {
    await db.guardarTarjeta(
      id: id,
      edicion: edicion,
      anverso: 'p',
      reverso: 'r',
      opciones: opciones,
      locator: '{"href":"c"}',
    );
    return (db.select(
      db.tarjetas,
    )..where(($TarjetasTable t) => t.id.equals(id))).getSingle();
  }

  List<String> ids(String lista, [int envio = 0]) => <String>[
    for (final Object? x in pc.envios[envio][lista] as List<dynamic>)
      (x! as Map<String, dynamic>)['id'] as String,
  ];

  test(
    'una tarjeta escrita aquí sube una vez, y la de un libro propio, nunca',
    () async {
      await escribir(
        't',
        'del-pc',
        opciones: '{"options":["a","b","c"],"correct":2}',
      );
      await escribir('local', 'propio');
      await repo.sync(PcFalso.pc);

      expect(ids('tarjetas'), <String>['t']);
      final Map<String, dynamic> t =
          (pc.envios.single['tarjetas'] as List<dynamic>).single
              as Map<String, dynamic>;
      expect(t['opciones'], <String>['a', 'b', 'c']);
      expect(t['correcta'], 2);
      expect(t['locator'], <String, dynamic>{'href': 'c'});
      expect(t['borrada'], isFalse);

      await repo.sync(PcFalso.pc);
      expect(pc.envios, hasLength(1), reason: 'ya no queda nada que subir');
    },
  );

  test('corregirla mientras sube la deja pendiente de nuevo', () async {
    final Tarjeta t = await escribir('t', 'del-pc');
    pc.alSubir = () async {
      pc.alSubir = null;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await db.guardarTarjeta(
        id: 't',
        edicion: 'del-pc',
        anverso: 'corregida',
        reverso: 'r',
        anterior: t,
      );
      return <String>[];
    };
    await repo.sync(PcFalso.pc);
    await repo.sync(PcFalso.pc);
    final Map<String, dynamic> ultima =
        (pc.envios.last['tarjetas'] as List<dynamic>).single
            as Map<String, dynamic>;
    expect(ultima['anverso'], 'corregida');
    expect((await db.select(db.tarjetas).getSingle()).pendiente, isFalse);
  });

  test('una quitada deja de verse, se dice al PC y desaparece', () async {
    final Tarjeta t = await escribir('t', 'del-pc');
    await repo.sync(PcFalso.pc);
    await db.quitarTarjeta(t);
    expect(await db.vigilarTarjetas().first, isEmpty);
    await repo.sync(PcFalso.pc);
    expect(
      ((pc.envios.last['tarjetas'] as List<dynamic>).single
          as Map<String, dynamic>)['borrada'],
      isTrue,
    );
    expect(await db.select(db.tarjetas).get(), isEmpty);
  });

  test('deshacer devuelve la tarjeta como estaba', () async {
    final Tarjeta t = await escribir('t', 'del-pc');
    await db.quitarTarjeta(t);
    await db.devolverTarjeta(t);
    final Tarjeta otra = (await db.vigilarTarjetas().first).single;
    expect(otra, t);
  });

  test('las correcciones de nombres suben en orden y se olvidan', () async {
    for (final (String id, String cambio) in <(String, String)>[
      ('z', '{"kind":"hide"}'),
      ('a', '{"kind":"reset"}'),
    ]) {
      await db.corregirNombres(
        (await db.edicion('del-pc'))!,
        nombres: '[]',
        id: id,
        nombre: 'Pip',
        cambio: cambio,
      );
    }
    await db.corregirNombres(
      (await db.edicion('propio'))!,
      nombres: '[{"clave":"pip","une_a":null}]',
      id: 'x',
      nombre: 'Pip',
      cambio: '{"kind":"hide"}',
    );
    await repo.sync(PcFalso.pc);
    expect(ids('nombres'), <String>['z', 'a']);
    expect(await db.select(db.cambiosDeNombres).get(), isEmpty);
    expect(
      (await db.edicion('propio'))!.nombres,
      '[{"clave":"pip","une_a":null}]',
    );
  });

  test('con una corrección sin subir no se pisa la de aquí', () async {
    final Map<String, dynamic> grabado = PcFalso.grabada('manifest');
    final Map<String, dynamic> cambio =
        (grabado['cambios'] as List<dynamic>).firstWhere(
              (Object? c) =>
                  (c! as Map<String, dynamic>)['entidad'] == 'edicion',
            )
            as Map<String, dynamic>;
    final Map<String, dynamic> datos = <String, dynamic>{
      ...(cambio['datos'] as Map<String, dynamic>),
      'nombres': <dynamic>[
        <String, dynamic>{'clave': 'joe', 'une_a': null},
      ],
    };
    pc.manifiesto = <String, dynamic>{
      ...grabado,
      'cambios': <dynamic>[
        <String, dynamic>{...cambio, 'clave': 'del-pc', 'datos': datos},
      ],
    };
    // El PC rechaza la subida: la corrección sigue siendo solo de aquí mientras
    // no se confirme, así que se mira antes de sincronizar del todo.
    await repo.sync(PcFalso.pc);
    expect(jsonDecode((await db.edicion('del-pc'))!.nombres), <dynamic>[
      <String, dynamic>{'clave': 'joe', 'une_a': null},
    ]);
  });

  test(
    'quitar un libro se lleva sus tarjetas, repasos y correcciones',
    () async {
      final Tarjeta t = await escribir('t', 'del-pc');
      await db.repasar('r', t, 'good');
      await db.corregirNombres(
        (await db.edicion('del-pc'))!,
        nombres: '[]',
        id: 'n',
        nombre: 'Pip',
        cambio: '{"kind":"hide"}',
      );
      await db.olvidarEdicion('del-pc');
      expect(await db.select(db.tarjetas).get(), isEmpty);
      expect(await db.select(db.repasos).get(), isEmpty);
      expect(await db.select(db.cambiosDeNombres).get(), isEmpty);
      expect(await db.edicion('propio'), isNotNull);
    },
  );
}
