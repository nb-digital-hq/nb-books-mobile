import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/core/motor/motor.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/sync/data/sync_repository.dart';

import '../../support/pc_falso.dart';

void main() {
  late AppDatabase db;
  late PcFalso pc;
  late SyncRepository repo;
  late Directory dir;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    pc = PcFalso();
    dir = Directory.systemTemp.createTempSync('nb-sync');
    repo = SyncRepository(
      db: db,
      dioFor: (_) => pc.dio(),
      carpetaDeLibros: Directory('${dir.path}/libros')..createSync(),
      carpetaDePortadas: Directory('${dir.path}/portadas')..createSync(),
    );
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  test(
    'el índice que da el PC trae títulos y sitio; uno anterior, nada',
    () async {
      final List<EntradaDelIndice> i = await repo.indiceDelPc(PcFalso.pc, 'e');
      expect(i, isNotEmpty);
      expect(i.every((EntradaDelIndice e) => e.titulo.isNotEmpty), isTrue);
      expect(i.first.locator['href'], isA<String>());
      pc.sinIndice = true;
      expect(await repo.indiceDelPc(PcFalso.pc, 'e'), isEmpty);
    },
  );

  test(
    'el manifiesto grabado por NB Books se aplica como edición del PC',
    () async {
      final ResultadoDeSync r = await repo.sync(PcFalso.pc);
      expect(r.recibidos, 1);
      final Edicion e = (await db.select(db.ediciones).get()).single;
      expect(e.titulo, 'libro');
      expect(e.origen, 'pc');
      expect(e.huella, startsWith('sha256:'));
    },
  );

  test(
    'vaciar temporales conserva el parcial en uso y limpia parciales inactivos',
    () async {
      await repo.sync(PcFalso.pc);
      final Edicion libro = (await db.select(db.ediciones).get()).single;
      final StreamController<Uint8List> bytes = StreamController<Uint8List>();
      pc.archivo = ResponseBody(bytes.stream, 200);
      final Completer<void> escrito = Completer<void>();
      final CancelToken cancelar = CancelToken();
      final Future<void> descarga = repo.descargar(
        PcFalso.pc,
        libro,
        temporal: true,
        cancelar: cancelar,
        progreso: (int recibido, int total) => escrito.complete(),
      );
      final Future<void> cancelada = expectLater(
        descarga,
        throwsA(isA<DioException>()),
      );
      bytes.add(Uint8List.fromList(<int>[1, 2, 3]));
      await escrito.future;
      final File activo = File(
        '${repo.carpetaTemporal.path}/${libro.huella!.replaceAll(':', '_')}.parcial',
      );
      final File viejo = File('${repo.carpetaTemporal.path}/viejo.parcial')
        ..writeAsStringSync('viejo');
      repo.vaciarTemporales();
      expect(await activo.exists(), isTrue);
      expect(await viejo.exists(), isFalse);
      cancelar.cancel();
      await bytes.close();
      await cancelada;
      repo.vaciarTemporales();
      expect(await activo.exists(), isFalse);
    },
  );

  test('la selección grabada por NB Books se lee sin perder campos', () async {
    final Seleccion s = await repo.seleccion(PcFalso.pc);
    expect(s.toJson().keys, containsAll(PcFalso.grabada('seleccion').keys));
  });

  test('una lápida del PC quita la edición del teléfono', () async {
    await repo.sync(PcFalso.pc);
    const String locator = '{"href":"c","locations":{}}';
    await db.apuntarPosicion('<id>', locator, 0.0);
    await db
        .into(db.anotaciones)
        .insert(
          AnotacionesCompanion.insert(
            id: 'a',
            edicion: '<id>',
            tipo: 'bookmark',
            locator: locator,
            creadaEn: ahoraIso(),
          ),
        );
    await db
        .into(db.sesiones)
        .insert(
          SesionesCompanion.insert(
            id: 's',
            edicion: '<id>',
            inicio: ahoraIso(),
            desde: locator,
          ),
        );
    await db
        .into(db.vocabulario)
        .insert(
          VocabularioCompanion.insert(
            id: 'v',
            edicion: '<id>',
            lema: 'texto',
            termino: 'texto',
            proveedor: 'local',
            locator: locator,
            creadaEn: ahoraIso(),
          ),
        );
    await db
        .into(db.tarjetas)
        .insert(
          TarjetasCompanion.insert(
            id: 't',
            edicion: const Value<String?>('<id>'),
            tipo: 'flashcard',
            anverso: 'pregunta',
            reverso: 'respuesta',
            base: '{}',
            venceEn: ahoraIso(),
          ),
        );
    await db
        .into(db.repasos)
        .insert(
          RepasosCompanion.insert(
            id: 'r',
            tarjeta: 't',
            calificacion: 'good',
            repasadoEn: ahoraIso(),
          ),
        );
    pc.manifiesto = <String, dynamic>{
      'cambios': <Map<String, dynamic>>[
        <String, dynamic>{
          'entidad': 'edicion',
          'clave': '<id>',
          'borrado': true,
          'version': 1,
        },
      ],
      'hay_mas': false,
      'siguiente': 1,
      'version_actual': 1,
    };
    await repo.sync(PcFalso.pc);
    expect(await db.select(db.ediciones).get(), isEmpty);
    expect(await db.select(db.posiciones).get(), isEmpty);
    expect(await db.select(db.anotaciones).get(), isEmpty);
    expect(await db.select(db.sesiones).get(), isEmpty);
    expect(await db.select(db.vocabulario).get(), isEmpty);
    expect(await db.select(db.tarjetas).get(), isEmpty);
    expect(await db.select(db.repasos).get(), isEmpty);
  });

  test(
    'confirma solo posiciones aceptadas del lote y conserva cambios en vuelo',
    () async {
      const String locator =
          '{"href":"c","locations":{"totalProgression":0.2}}';
      const String nuevo = '{"href":"c","locations":{"totalProgression":0.4}}';
      for (final String id in <String>['aceptada', 'rechazada', 'editada']) {
        await db.apuntarPosicion(id, locator, 0.2);
      }
      pc.alSubir = () async {
        await db.apuntarPosicion('editada', nuevo, 0.4);
        await db.apuntarPosicion('nueva', nuevo, 0.4);
        return <String>['rechazada'];
      };
      final ResultadoDeSync resultado = await repo.sync(PcFalso.pc);
      expect(resultado.rechazados, 1);
      expect((await db.posicion('aceptada', 'telefono'))!.pendiente, isFalse);
      for (final String id in <String>['rechazada', 'editada', 'nueva']) {
        expect((await db.posicion(id, 'telefono'))!.pendiente, isTrue);
      }
      expect((await db.posicion('editada', 'telefono'))!.locator, nuevo);
    },
  );

  test(
    'envía más de 300 posiciones en lotes sin perder las restantes',
    () async {
      const String locator = '{"href":"c","locations":{}}';
      await db.transaction(() async {
        for (int i = 0; i < 303; i++) {
          await db.apuntarPosicion('e-$i', locator, 0);
        }
      });
      await repo.sync(PcFalso.pc);
      expect(
        pc.envios.map(
          (Map<String, dynamic> e) => (e['posiciones'] as List<dynamic>).length,
        ),
        <int>[300, 3],
      );
      expect(
        (await db.select(db.posiciones).get()).where(
          (Posicion p) => p.pendiente,
        ),
        isEmpty,
      );
    },
  );
}
