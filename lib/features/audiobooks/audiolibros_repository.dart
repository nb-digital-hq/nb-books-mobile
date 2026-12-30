import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';

import '../../core/security/secure_store.dart';
import '../../data/db/database.dart';
import '../../data/db/tables.dart';

/// El audio que NB Books preparó de los libros elegidos: la lista, su descarga y
/// por dónde se va. Prepararlo es cosa del PC (ADR-011).
class AudiolibrosRepository {
  AudiolibrosRepository({
    required this.db,
    required this.dioFor,
    required this.carpeta,
  });

  final AppDatabase db;
  final Dio Function(PairedPc pc) dioFor;
  final Directory carpeta;

  /// Lo que falta para el final y ya cuenta como terminado, como en el PC.
  static const int margenDelFinalMs = 15000;

  final Set<String> _enCurso = <String>{};

  File archivoDe(String id) => File(
    '${carpeta.path}/${id.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_')}.ogg',
  );

  /// Trae la lista del PC. Lo que se escuchó aquí y no ha subido no se pisa; lo que
  /// el PC ya no tiene se quita, con su archivo.
  Future<void> actualizar(PairedPc pc) async {
    final List<Map<String, dynamic>> lista;
    try {
      final Response<dynamic> r = await dioFor(
        pc,
      ).get<dynamic>('/api/v1/audiolibros');
      lista = ((r.data as Map<String, dynamic>)['audiolibros'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
    } on DioException catch (e) {
      // Un NB Books anterior a la 1.1.0 no tiene audiolibros que enseñar.
      if (e.response?.statusCode == 404) return;
      rethrow;
    }
    final List<String> sobran = <String>[];
    await db.transaction(() async {
      final Map<String, Audiolibro> aqui = <String, Audiolibro>{
        for (final Audiolibro a in await db.select(db.audiolibros).get())
          a.id: a,
      };
      for (final Map<String, dynamic> j in lista) {
        final String id = j['id'] as String;
        final Audiolibro? anterior = aqui.remove(id);
        final int bytes = (j['bytes'] as num).toInt();
        final bool cambio = anterior != null && anterior.bytes != bytes;
        if (cambio) sobran.add(id);
        final bool deAqui = anterior?.pendiente ?? false;
        await db
            .into(db.audiolibros)
            .insertOnConflictUpdate(
              AudiolibrosCompanion.insert(
                id: id,
                edicion: j['edicion'] as String,
                titulo: j['titulo'] as String? ?? '',
                entero: j['entero'] as bool? ?? true,
                voz: Value<String>(j['voz'] as String? ?? ''),
                parcial: Value<bool>(j['parcial'] as bool? ?? false),
                duracionMs: (j['duracion_ms'] as num).toInt(),
                bytes: bytes,
                posicionMs: deAqui
                    ? const Value<int>.absent()
                    : Value<int>((j['posicion_ms'] as num?)?.toInt() ?? 0),
                terminado: deAqui
                    ? const Value<bool>.absent()
                    : Value<bool>(j['terminado'] as bool? ?? false),
                escuchadoEn: deAqui
                    ? const Value<String?>.absent()
                    : Value<String?>(j['escuchado_en'] as String?),
                ruta: cambio
                    ? const Value<String?>(null)
                    : const Value<String?>.absent(),
                detalle: cambio
                    ? const Value<String?>(null)
                    : const Value<String?>.absent(),
              ),
            );
      }
      await (db.delete(
        db.audiolibros,
      )..where((Audiolibros a) => a.id.isIn(aqui.keys))).go();
    });
    for (final String id in sobran) {
      _borrarArchivos(id);
    }
    _barrer(<String>{
      for (final Map<String, dynamic> j in lista) j['id'] as String,
    });
  }

  /// Borra el audio que ya no es de ninguno. Se mira la carpeta y no la tabla: al
  /// quitar un libro de la selección, su fila se va antes de llegar aquí.
  void _barrer(Set<String> ids) {
    if (!carpeta.existsSync()) return;
    final Set<String> valen = <String>{
      for (final String id in ids.union(_enCurso)) ...<String>{
        archivoDe(id).path,
        '${archivoDe(id).path}.parcial',
      },
    };
    for (final File f in carpeta.listSync().whereType<File>()) {
      if (!valen.contains(f.path)) f.deleteSync();
    }
  }

  /// Lo que ocupan, con lo que quedó a medio bajar.
  int bytesEnDisco() => !carpeta.existsSync()
      ? 0
      : carpeta.listSync().whereType<File>().fold<int>(
          0,
          (int t, File f) => t + f.lengthSync(),
        );

  /// Descarga uno: primero lo que permite seguirlo y después el audio, que se
  /// reanuda donde se quedó.
  Future<void> descargar(
    PairedPc pc,
    Audiolibro a, {
    void Function(int recibido, int total)? progreso,
    CancelToken? cancelar,
  }) async {
    if (!_enCurso.add(a.id)) throw StateError('Descarga en curso');
    try {
      await carpeta.create(recursive: true);
      final Dio dio = dioFor(pc);
      final Response<dynamic> detalle = await dio.get<dynamic>(
        '/api/v1/audiolibros/${Uri.encodeComponent(a.id)}',
        cancelToken: cancelar,
      );
      final File destino = archivoDe(a.id);
      final File parcial = File('${destino.path}.parcial');
      int yaHay = await parcial.exists() ? await parcial.length() : 0;
      if (yaHay > a.bytes) {
        await parcial.delete();
        yaHay = 0;
      }
      if (yaHay != a.bytes || yaHay == 0) {
        final Response<ResponseBody> r = await dio.get<ResponseBody>(
          '/api/v1/audio/${Uri.encodeComponent(a.id)}',
          options: Options(
            responseType: ResponseType.stream,
            receiveTimeout: const Duration(minutes: 5),
            headers: <String, dynamic>{if (yaHay > 0) 'Range': 'bytes=$yaHay-'},
          ),
          cancelToken: cancelar,
        );
        final bool reanuda = r.statusCode == 206;
        int recibido = reanuda ? yaHay : 0;
        final RandomAccessFile salida = await parcial.open(
          mode: reanuda ? FileMode.append : FileMode.write,
        );
        try {
          await for (final List<int> trozo in r.data!.stream) {
            if (cancelar?.cancelError case final DioException e) throw e;
            await salida.writeFrom(trozo);
            recibido += trozo.length;
            progreso?.call(recibido, a.bytes);
          }
        } finally {
          await salida.close();
        }
      }
      if (cancelar?.cancelError case final DioException e) throw e;
      if (await parcial.length() != a.bytes) {
        await parcial.delete();
        throw const FileSystemException('El audio no llegó entero');
      }
      await parcial.rename(destino.path);
      await _escribir(
        a.id,
        AudiolibrosCompanion(
          ruta: Value<String?>(destino.path),
          detalle: Value<String?>(jsonEncode(detalle.data)),
        ),
      );
    } finally {
      _enCurso.remove(a.id);
    }
  }

  /// Quita el archivo del teléfono. El audiolibro sigue en la lista.
  Future<void> quitarDescarga(String id) async {
    await _escribir(
      id,
      const AudiolibrosCompanion(
        ruta: Value<String?>(null),
        detalle: Value<String?>(null),
      ),
    );
    _borrarArchivos(id);
  }

  /// Apunta por dónde se va. Terminarlo sigue la misma regla que en el PC.
  Future<void> apuntar(Audiolibro a, int posicionMs) => _escribir(
    a.id,
    AudiolibrosCompanion(
      posicionMs: Value<int>(posicionMs.clamp(0, a.duracionMs)),
      terminado: Value<bool>(terminadoEn(posicionMs, a.duracionMs)),
      escuchadoEn: Value<String?>(ahoraIso()),
      pendiente: const Value<bool>(true),
    ),
  );

  Future<void> _escribir(String id, AudiolibrosCompanion c) => (db.update(
    db.audiolibros,
  )..where((Audiolibros x) => x.id.equals(id))).write(c);

  void _borrarArchivos(String id) {
    final File f = archivoDe(id);
    for (final File x in <File>[f, File('${f.path}.parcial')]) {
      if (x.existsSync()) x.deleteSync();
    }
  }
}

/// Los últimos quince segundos, o el último 5 % en los cortos.
bool terminadoEn(int posicionMs, int duracionMs) {
  if (duracionMs <= 0) return false;
  final int cinco = duracionMs ~/ 20;
  final int margen = cinco < AudiolibrosRepository.margenDelFinalMs
      ? cinco
      : AudiolibrosRepository.margenDelFinalMs;
  return posicionMs >= duracionMs - margen;
}
