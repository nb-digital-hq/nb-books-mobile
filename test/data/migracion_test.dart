import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:sqlite3/sqlite3.dart';

/// Deja una base recién creada como la dejaba la 1.0.0: sin lo que añade la
/// versión 2 del esquema.
Future<Database> _baseDeLaPrimera() async {
  final Database cruda = sqlite3.openInMemory();
  final AppDatabase db = AppDatabase(
    NativeDatabase.opened(cruda, closeUnderlyingOnClose: false),
  );
  await db.customSelect('SELECT 1').get();
  await db.close();
  cruda.execute('DROP TABLE cambios_de_nombres');
  cruda.execute('ALTER TABLE ediciones DROP COLUMN nombres');
  cruda.execute('ALTER TABLE ediciones DROP COLUMN largo');
  cruda.execute('DROP TABLE tarjetas');
  cruda.execute(
    'CREATE TABLE tarjetas (id TEXT NOT NULL, edicion TEXT, tipo TEXT NOT NULL, '
    'anverso TEXT NOT NULL, reverso TEXT NOT NULL, opciones TEXT, '
    'base TEXT NOT NULL, repeticiones INTEGER NOT NULL DEFAULT 0, '
    'intervalo_dias INTEGER NOT NULL DEFAULT 0, '
    'facilidad REAL NOT NULL DEFAULT 2.5, vence_en TEXT NOT NULL, '
    'repasada_en TEXT, PRIMARY KEY (id))',
  );
  cruda.execute('PRAGMA user_version = 1');
  return cruda;
}

void main() {
  test('la base de la 1.0.0 sube de versión sin perder nada', () async {
    final Database cruda = await _baseDeLaPrimera();
    cruda.execute(
      "INSERT INTO ediciones (id, titulo, tipo, anadida_en) "
      "VALUES ('e', 'Un libro', 'application/epub+zip', '2026-01-01T00:00:00Z')",
    );
    cruda.execute(
      "INSERT INTO tarjetas (id, edicion, tipo, anverso, reverso, base, vence_en) "
      "VALUES ('t', 'e', 'flashcard', 'p', 'r', '{}', '2026-01-01T00:00:00Z')",
    );
    cruda.execute(
      "INSERT INTO ajustes (clave, valor) VALUES ('sync_version', '40'), "
      "('estudio_vista', 'notas')",
    );

    final AppDatabase db = AppDatabase(NativeDatabase.opened(cruda));
    addTearDown(db.close);
    final Edicion e = (await db.select(db.ediciones).get()).single;
    expect((e.titulo, e.nombres), ('Un libro', '[]'));
    final Tarjeta t = (await db.select(db.tarjetas).get()).single;
    expect(
      (t.anverso, t.clase, t.borrada, t.pendiente),
      ('p', 'generada', false, false),
    );
    await expectLater(
      db.customStatement("UPDATE tarjetas SET locator = '12'"),
      throwsA(isA<SqliteException>()),
    );
    expect(await db.select(db.cambiosDeNombres).get(), isEmpty);
    // Lo del PC se vuelve a pedir entero; lo elegido en el teléfono se queda.
    expect(await db.ajuste('sync_version'), isNull);
    expect(await db.ajuste('estudio_vista'), 'notas');
  });
}
