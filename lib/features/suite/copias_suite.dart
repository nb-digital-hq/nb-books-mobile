import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/db/database.dart';

/// Copias automáticas para el relevo de copias de NB Hub Mobile (contrato de la suite 1.1).
///
/// Una vez al día, con la app abierta, se escribe una instantánea coherente de la base
/// (`VACUUM INTO`) en `copias/nb.books-AAAAMMDDTHHMMSSZ.nbexport` y se conservan las tres
/// últimas. Las lee NB Hub Mobile por el proveedor firmado `SuitePuente`, y la persona puede
/// guardarse una fuera o recuperar lo que le falte (Configuración, Copias de seguridad).

/// Copias conservadas.
const int copiasConservadas = 3;

final RegExp _nombre = RegExp(r'^nb\.books-\d{8}T\d{6}Z\.nbexport$');

/// Nombre de la copia para el instante [t] (UTC).
String nombreDeCopia(DateTime t) {
  final DateTime u = t.toUtc();
  String d(int n, [int w = 2]) => n.toString().padLeft(w, '0');
  return 'nb.books-${d(u.year, 4)}${d(u.month)}${d(u.day)}T${d(u.hour)}${d(u.minute)}${d(u.second)}Z.nbexport';
}

/// Copias válidas de [dir], de la más antigua a la más reciente.
List<File> copiasEn(Directory dir) {
  if (!dir.existsSync()) return <File>[];
  final List<File> v =
      dir
          .listSync()
          .whereType<File>()
          .where((File f) => _nombre.hasMatch(p.basename(f.path)))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
  return v;
}

/// Si toca una copia: no hay ninguna o la última tiene más de un día.
bool tocaCopia(List<File> copias, DateTime ahora) {
  if (copias.isEmpty) return true;
  return ahora.difference(copias.last.lastModifiedSync()) >=
      const Duration(days: 1);
}

/// Borra las más antiguas hasta dejar [conservar].
void rotarCopias(Directory dir, [int conservar = copiasConservadas]) {
  final List<File> v = copiasEn(dir);
  for (final File f in v.take(
    v.length - conservar < 0 ? 0 : v.length - conservar,
  )) {
    try {
      f.deleteSync();
    } on FileSystemException {
      // Si no se puede borrar, se intenta en la próxima copia.
    }
  }
}

/// La carpeta de las copias, dentro de los documentos de la app.
Future<Directory> carpetaDeCopias([Directory? base]) async => Directory(
  p.join((base ?? await getApplicationDocumentsDirectory()).path, 'copias'),
);

/// El instante de una copia, por su nombre.
DateTime fechaDeCopia(File f) {
  final String t = p.basename(f.path).substring('nb.books-'.length);
  int n(int de, int a) => int.parse(t.substring(de, a));
  return DateTime.utc(
    n(0, 4),
    n(4, 6),
    n(6, 8),
    n(9, 11),
    n(11, 13),
    n(13, 15),
  );
}

/// Escribe una copia ahora mismo y retira las que sobran.
Future<File> hacerCopia(AppDatabase db, Directory dir) async {
  await dir.create(recursive: true);
  final File destino = File(p.join(dir.path, nombreDeCopia(DateTime.now())));
  // Dos en el mismo segundo son la misma.
  if (!destino.existsSync()) {
    await db.customStatement('VACUUM INTO ?', <Object?>[destino.path]);
  }
  rotarCopias(dir);
  return destino;
}

/// Crea la copia del día si toca. Los fallos no interrumpen la app.
Future<void> copiaAutomaticaSiToca(AppDatabase db, {Directory? base}) async {
  try {
    final Directory dir = await carpetaDeCopias(base);
    if (tocaCopia(copiasEn(dir), DateTime.now())) await hacerCopia(db, dir);
  } on Object {
    // Sin espacio o sin permisos: la próxima apertura lo vuelve a intentar.
  }
}

/// El archivo elegido no es una copia de NB Books Mobile, o es de una versión posterior.
class CopiaIlegible implements Exception {
  const CopiaIlegible();
}

/// Lo que se recuperó de una copia: cuántas cosas volvieron y de cuántos libros que no están
/// en este teléfono se quedó algo sin traer.
typedef Recuperado = ({int cosas, int librosQueFaltan});

/// Suma a la base lo que hay en la copia y aquí falta: dónde se iba, notas y marcas, sesiones,
/// palabras, tarjetas propias y repasos.
///
/// Nunca pisa ni borra: si algo está en los dos lados, vale lo de aquí, también si aquí se
/// quitó. Solo entra lo de los libros que están en la biblioteca del teléfono; su identidad
/// sale del archivo, así que al volver a añadir uno basta con repetir. De los libros del PC
/// manda el PC, y la siguiente sincronización deja lo que él diga.
Future<Recuperado> recuperarDeCopia(AppDatabase db, File copia) async {
  // Abrir un archivo que no es SQLite no falla hasta leerlo, y uno que no existe se crearía.
  final RandomAccessFile f = await copia.open();
  final List<int> cabeza = await f.read(16).whenComplete(f.close);
  if (String.fromCharCodes(cabeza) != 'SQLite format 3\u0000') {
    throw const CopiaIlegible();
  }
  try {
    await db.customStatement('ATTACH DATABASE ? AS copia', <Object?>[
      copia.path,
    ]);
  } on Exception {
    throw const CopiaIlegible();
  }
  try {
    Future<List<QueryRow>> leer(String sql) => db.customSelect(sql).get();
    final int version = (await leer(
      'PRAGMA copia.user_version',
    )).single.read<int>('user_version');
    if (version < 1 || version > db.schemaVersion) throw const CopiaIlegible();

    const String suyo = 'edicion IN (SELECT id FROM main.ediciones)';
    final Map<TableInfo<Table, Object?>, String> tablas =
        <TableInfo<Table, Object?>, String>{
          db.posiciones: suyo,
          db.anotaciones: suyo,
          db.sesiones: suyo,
          db.vocabulario: suyo,
          db.tarjetas: '(edicion IS NULL OR $suyo)',
          // Después de las tarjetas, que son de quien cuelgan.
          db.repasos: 'tarjeta IN (SELECT id FROM main.tarjetas)',
        };
    return await db.transaction(() async {
      int cosas = 0;
      for (final MapEntry<TableInfo<Table, Object?>, String> t
          in tablas.entries) {
        final String nombre = t.key.actualTableName;
        final Set<String> alli = <String>{
          for (final QueryRow r in await leer(
            'PRAGMA copia.table_info("$nombre")',
          ))
            r.read<String>('name'),
        };
        if (alli.isEmpty) throw const CopiaIlegible();
        // Una copia de una versión anterior puede no traer todas las columnas.
        final String columnas = t.key.$columns
            .map((GeneratedColumn<Object> c) => c.name)
            .where(alli.contains)
            .map((String c) => '"$c"')
            .join(', ');
        cosas += await db.customUpdate(
          'INSERT OR IGNORE INTO main."$nombre" ($columnas) '
          'SELECT $columnas FROM copia."$nombre" WHERE ${t.value}',
          updates: <TableInfo<Table, Object?>>{t.key},
          updateKind: UpdateKind.insert,
        );
      }
      final int faltan = (await leer(
        'SELECT count(*) AS n FROM (SELECT edicion FROM copia.anotaciones '
        "UNION SELECT edicion FROM copia.posiciones WHERE dispositivo = 'telefono' "
        'UNION SELECT edicion FROM copia.sesiones) '
        'WHERE edicion NOT IN (SELECT id FROM main.ediciones)',
      )).single.read<int>('n');
      return (cosas: cosas, librosQueFaltan: faltan);
    });
  } on CopiaIlegible {
    rethrow;
  } on Exception {
    throw const CopiaIlegible();
  } finally {
    await db.customStatement('DETACH DATABASE copia');
  }
}
