import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../profile/perfil.dart';

/// Lectura del día para el hábito «Leer» de NB SelfCare Mobile (contrato de la suite 1.1).
///
/// Mismo formato que `lectura-v1.json` de NB Books en el PC
/// (`src-tauri/src/suite/puentes.rs`): versión, app, `actualizado` en segundos UNIX,
/// minutos y páginas de hoy, racha y meta diaria. Solo lo lee NB SelfCare Mobile por el
/// proveedor firmado `SuitePuente` (método `lectura`); nada sale del teléfono. Los
/// minutos ya cuentan lo leído en el PC, porque las sesiones llegan con la sincronización.

/// Nombre del archivo, dentro de `puentes/` de los documentos de la app.
const String archivoLectura = 'lectura-v1.json';

/// El cuerpo del archivo para unas estadísticas, escritas en el instante [ahora].
Map<String, Object> lecturaDelDia(
  Estadisticas e,
  DateTime ahora,
) => <String, Object>{
  'version': 1,
  'app': 'nb.books',
  'actualizado': ahora.millisecondsSinceEpoch ~/ 1000,
  'minutosHoy': e.diasSemana.isEmpty ? 0 : e.diasSemana.last,
  // El móvil no cuenta páginas: avanza por posiciones de lectura, no por folios.
  'paginasHoy': 0,
  'rachaDias': e.racha,
  // NB Books Mobile no tiene meta diaria: NB SelfCare aplica sus 10 minutos.
  'metaMinutos': 0,
};

/// Escribe el archivo de forma atómica (temporal y renombrado). Los fallos se ignoran:
/// NB SelfCare Mobile lo trata como «sin datos».
Future<void> publicarLectura(Estadisticas e, {Directory? base}) async {
  try {
    final Directory dir = Directory(
      p.join(
        (base ?? await getApplicationDocumentsDirectory()).path,
        'puentes',
      ),
    );
    await dir.create(recursive: true);
    final File tmp = File(p.join(dir.path, '$archivoLectura.tmp'));
    await tmp.writeAsString(jsonEncode(lecturaDelDia(e, DateTime.now())));
    await tmp.rename(p.join(dir.path, archivoLectura));
  } on Object {
    // Sin espacio o sin permisos: se reintenta con el próximo cambio.
  }
}
