import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/audiobooks/audiolibros_repository.dart';
import 'package:nb_books_mobile/features/sync/data/sync_repository.dart';

import '../../support/pc_falso.dart';

/// Un PC con un audiolibro. Corta la descarga donde se le diga.
class _PcConAudio implements HttpClientAdapter {
  List<Map<String, dynamic>> lista = <Map<String, dynamic>>[];
  Uint8List audio = Uint8List.fromList(List<int>.generate(100, (int i) => i));
  int? cortarEn;
  bool antiguo = false;
  final List<String?> rangos = <String?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (o.path.startsWith('/api/v1/audio/')) {
      final String? rango = o.headers['Range'] as String?;
      rangos.add(rango);
      final int desde = rango == null
          ? 0
          : int.parse(rango.replaceAll(RegExp('[^0-9]'), ''));
      final Uint8List resto = audio.sublist(desde, cortarEn);
      return ResponseBody.fromBytes(resto, rango == null ? 200 : 206);
    }
    if (antiguo) return ResponseBody.fromString('{}', 404);
    return ResponseBody.fromString(
      o.path == '/api/v1/audiolibros'
          ? '{"audiolibros":[${lista.map(_json).join(',')}]}'
          : '{"capitulos":[],"marcas":[],"frases":[[0,900,"Hola.",true]]}',
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  static String _json(Map<String, dynamic> m) =>
      '{${m.entries.map((MapEntry<String, dynamic> e) => '"${e.key}":${e.value is String ? '"${e.value}"' : e.value}').join(',')}}';

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _uno({int bytes = 100, int posicion = 0}) =>
    <String, dynamic>{
      'id': 'a1',
      'edicion': 'e',
      'titulo': 'Un libro',
      'entero': true,
      'voz': 'v',
      'parcial': false,
      'duracion_ms': 600000,
      'bytes': bytes,
      'posicion_ms': posicion,
      'terminado': false,
      'escuchado_en': null,
    };

void main() {
  late AppDatabase db;
  late _PcConAudio pc;
  late AudiolibrosRepository repo;
  late Directory dir;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    pc = _PcConAudio()..lista = <Map<String, dynamic>>[_uno(posicion: 5000)];
    dir = Directory.systemTemp.createTempSync('nb-audio');
    repo = AudiolibrosRepository(
      db: db,
      dioFor: (_) =>
          Dio(BaseOptions(baseUrl: PcFalso.pc.baseUrl))..httpClientAdapter = pc,
      carpeta: Directory('${dir.path}/audio'),
    );
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<Audiolibro> uno() async =>
      (await db.select(db.audiolibros).get()).single;

  test('lo escuchado aquí no lo pisa la lista del PC', () async {
    await repo.actualizar(PcFalso.pc);
    expect((await uno()).posicionMs, 5000);
    await repo.apuntar(await uno(), 90000);
    await repo.actualizar(PcFalso.pc);
    expect(((await uno()).posicionMs, (await uno()).pendiente), (90000, true));
  });

  test('una descarga cortada se reanuda donde se quedó', () async {
    await repo.actualizar(PcFalso.pc);
    // Se corta a la mitad: el parcial no vale como audio.
    pc.cortarEn = 40;
    await expectLater(
      repo.descargar(PcFalso.pc, await uno()),
      throwsA(isA<FileSystemException>()),
    );
    expect((await uno()).ruta, isNull);
    expect(repo.archivoDe('a1').existsSync(), isFalse);

    pc.cortarEn = null;
    final File parcial = File('${repo.archivoDe('a1').path}.parcial')
      ..writeAsBytesSync(pc.audio.sublist(0, 60));
    await repo.descargar(PcFalso.pc, await uno());
    expect(pc.rangos.last, 'bytes=60-');
    expect(parcial.existsSync(), isFalse);
    expect(repo.archivoDe('a1').readAsBytesSync(), pc.audio);
    expect((await uno()).detalle, contains('Hola.'));
  });

  test('preparado de nuevo en el PC, lo de aquí deja de valer', () async {
    await repo.actualizar(PcFalso.pc);
    await repo.descargar(PcFalso.pc, await uno());
    pc.lista = <Map<String, dynamic>>[_uno(bytes: 120)];
    await repo.actualizar(PcFalso.pc);
    expect((await uno()).ruta, isNull);
    expect(repo.archivoDe('a1').existsSync(), isFalse);

    pc.lista = <Map<String, dynamic>>[];
    await repo.actualizar(PcFalso.pc);
    expect(await db.select(db.audiolibros).get(), isEmpty);
  });

  test('quitar el libro de la selección se lleva también su audio', () async {
    await repo.actualizar(PcFalso.pc);
    await repo.descargar(PcFalso.pc, await uno());
    expect(repo.bytesEnDisco(), 100);
    // El manifiesto quita la edición, y con ella la fila, antes de pedir la lista.
    await db.olvidarEdicion('e');
    pc.lista = <Map<String, dynamic>>[];
    await repo.actualizar(PcFalso.pc);
    expect(repo.bytesEnDisco(), 0);
  });

  test('un NB Books sin audiolibros no rompe la sincronización', () async {
    pc.antiguo = true;
    await repo.actualizar(PcFalso.pc);
    expect(await db.select(db.audiolibros).get(), isEmpty);
  });

  test('por dónde se va sube una vez al PC', () async {
    await db
        .into(db.audiolibros)
        .insert(
          AudiolibrosCompanion.insert(
            id: 'a1',
            edicion: 'e',
            titulo: 'Un libro',
            entero: true,
            duracionMs: 600000,
            bytes: 1,
            posicionMs: const Value<int>(1000),
          ),
        );
    await repo.apuntar(await uno(), 590000);
    expect((await uno()).terminado, isTrue);
    final PcFalso otro = PcFalso(
      manifiesto: <String, dynamic>{
        'cambios': <dynamic>[],
        'hay_mas': false,
        'siguiente': 0,
        'version_actual': 0,
      },
    );
    final SyncRepository sync = SyncRepository(
      db: db,
      dioFor: (_) => otro.dio(),
      carpetaDeLibros: dir,
      carpetaDePortadas: dir,
    );
    await sync.sync(PcFalso.pc);
    await sync.sync(PcFalso.pc);
    expect(otro.envios, hasLength(1));
    expect(
      ((otro.envios.single['escuchas'] as List<dynamic>).single
          as Map<String, dynamic>)['posicion_ms'],
      590000,
    );
  });

  test('terminar es llegar a los últimos quince segundos, o al 5 %', () {
    expect(terminadoEn(584999, 600000), isFalse);
    expect(terminadoEn(585000, 600000), isTrue);
    expect(terminadoEn(9499, 10000), isFalse);
    expect(terminadoEn(9500, 10000), isTrue);
    expect(terminadoEn(0, 0), isFalse);
  });
}
