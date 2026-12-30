import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'database.g.dart';

/// La base del teléfono (Drift sobre SQLite). Réplica de lo que el teléfono
/// eligió del PC más lo que hace en él. Ver docs/architecture/storage.md.
///
/// Una migración publicada no se edita nunca: se añade la siguiente.
@DriftDatabase(
  tables: <Type>[
    Ediciones,
    Colecciones,
    Anotaciones,
    Posiciones,
    Sesiones,
    Vocabulario,
    Tarjetas,
    CambiosDeNombres,
    Audiolibros,
    Repasos,
    Notas,
    Ajustes,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'nb_books'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX anotaciones_por_edicion ON anotaciones (edicion)',
      );
      await customStatement(
        'CREATE INDEX repasos_por_tarjeta ON repasos (tarjeta, repasado_en)',
      );
    },
    onUpgrade: (Migrator m, int desde, int hasta) async {
      if (desde < 2) {
        await m.addColumn(ediciones, ediciones.nombres);
        await m.addColumn(ediciones, ediciones.largo);
        // Se rehace entera: la comprobación del Locator es de la tabla.
        await m.alterTable(
          TableMigration(
            tarjetas,
            newColumns: <GeneratedColumn<Object>>[
              tarjetas.clase,
              tarjetas.locator,
              tarjetas.creadaEn,
              tarjetas.editadaEn,
              tarjetas.borrada,
              tarjetas.pendiente,
            ],
          ),
        );
        await m.createTable(cambiosDeNombres);
        await m.createTable(audiolibros);
        // Lo que ya estaba llegó sin esos datos: se vuelve a pedir entero.
        await (delete(
          ajustes,
        )..where((Ajustes a) => a.clave.equals('sync_version'))).go();
      }
    },
    beforeOpen: (OpeningDetails d) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  // --- Ajustes -------------------------------------------------------------

  Future<String?> ajuste(String clave) async => (await (select(
    ajustes,
  )..where((Ajustes a) => a.clave.equals(clave))).getSingleOrNull())?.valor;

  Future<void> fijarAjuste(String clave, String valor) => into(
    ajustes,
  ).insertOnConflictUpdate(AjustesCompanion.insert(clave: clave, valor: valor));

  Future<void> borrarAjuste(String clave) =>
      (delete(ajustes)..where((Ajustes a) => a.clave.equals(clave))).go();

  Stream<String?> vigilarAjuste(String clave) =>
      (select(ajustes)..where((Ajustes a) => a.clave.equals(clave)))
          .watchSingleOrNull()
          .map((Ajuste? a) => a?.valor);

  // --- Biblioteca ----------------------------------------------------------

  Stream<List<Edicion>> vigilarEdiciones() =>
      (select(ediciones)..orderBy(<OrderClauseGenerator<Ediciones>>[
            (Ediciones e) => OrderingTerm.asc(e.titulo),
          ]))
          .watch();

  Future<Edicion?> edicion(String id) => (select(
    ediciones,
  )..where((Ediciones e) => e.id.equals(id))).getSingleOrNull();

  Stream<Edicion?> vigilarEdicion(String id) => (select(
    ediciones,
  )..where((Ediciones e) => e.id.equals(id))).watchSingleOrNull();

  /// Borra una edición y todo lo que cuelga de ella.
  Future<void> olvidarEdicion(String id) => transaction(() async {
    final JoinedSelectStatement<HasResultSet, dynamic> suyas =
        selectOnly(tarjetas)
          ..addColumns(<Expression<Object>>[tarjetas.id])
          ..where(tarjetas.edicion.equals(id));
    await (delete(
      repasos,
    )..where((Repasos r) => r.tarjeta.isInQuery(suyas))).go();
    await (delete(
      posiciones,
    )..where((Posiciones x) => x.edicion.equals(id))).go();
    await (delete(
      anotaciones,
    )..where((Anotaciones x) => x.edicion.equals(id))).go();
    await (delete(sesiones)..where((Sesiones x) => x.edicion.equals(id))).go();
    await (delete(
      vocabulario,
    )..where((Vocabulario x) => x.edicion.equals(id))).go();
    await (delete(tarjetas)..where((Tarjetas x) => x.edicion.equals(id))).go();
    await (delete(
      cambiosDeNombres,
    )..where((CambiosDeNombres x) => x.edicion.equals(id))).go();
    await (delete(
      audiolibros,
    )..where((Audiolibros x) => x.edicion.equals(id))).go();
    await (delete(ediciones)..where((Ediciones x) => x.id.equals(id))).go();
  });

  /// Los audiolibros, primero el último que se escuchó y luego por título.
  Stream<List<Audiolibro>> vigilarAudiolibros() =>
      (select(audiolibros)..orderBy(<OrderClauseGenerator<Audiolibros>>[
            (Audiolibros a) => OrderingTerm(
              expression: a.escuchadoEn,
              mode: OrderingMode.desc,
              nulls: NullsOrder.last,
            ),
            (Audiolibros a) => OrderingTerm.asc(a.titulo),
          ]))
          .watch();

  Stream<List<Coleccion>> vigilarColecciones() =>
      (select(colecciones)..orderBy(<OrderClauseGenerator<Colecciones>>[
            (Colecciones c) => OrderingTerm.asc(c.nombre),
          ]))
          .watch();

  // --- Posiciones ----------------------------------------------------------

  Future<Posicion?> posicion(String edicion, String dispositivo) =>
      (select(posiciones)..where(
            (Posiciones p) =>
                p.edicion.equals(edicion) & p.dispositivo.equals(dispositivo),
          ))
          .getSingleOrNull();

  Stream<List<Posicion>> vigilarPosiciones() => select(posiciones).watch();

  /// Apunta dónde va este teléfono. Nunca toca la del PC.
  Future<void> apuntarPosicion(
    String edicion,
    String locator,
    double? progresion,
  ) => into(posiciones).insertOnConflictUpdate(
    PosicionesCompanion.insert(
      edicion: edicion,
      dispositivo: 'telefono',
      locator: locator,
      progresion: Value<double?>(progresion),
      actualizadoEn: ahoraIso(),
      pendiente: const Value<bool>(true),
    ),
  );

  // --- Anotaciones ---------------------------------------------------------

  Stream<List<Anotacion>> vigilarAnotaciones(String edicion) =>
      (select(anotaciones)
            ..where(
              (Anotaciones a) => a.edicion.equals(edicion) & a.bajaEn.isNull(),
            )
            ..orderBy(<OrderClauseGenerator<Anotaciones>>[
              (Anotaciones a) => OrderingTerm.asc(a.creadaEn),
            ]))
          .watch();

  Stream<List<Anotacion>> vigilarTodasLasAnotaciones() =>
      (select(anotaciones)
            ..where((Anotaciones a) => a.bajaEn.isNull())
            ..orderBy(<OrderClauseGenerator<Anotaciones>>[
              (Anotaciones a) => OrderingTerm.desc(a.creadaEn),
            ]))
          .watch();

  /// Si ya hay un marcador puesto en ese mismo sitio del libro.
  Future<bool> hayMarcadorEn(
    String edicion,
    Map<String, dynamic> locator,
  ) async {
    String sitio(Map<String, dynamic> l) {
      final Map<String, dynamic> en =
          l['locations'] as Map<String, dynamic>? ?? const <String, dynamic>{};
      final Object? marcas = en['fragments'];
      final bool exacto = marcas is List<dynamic> && marcas.isNotEmpty;
      return jsonEncode(<Object?>[
        l['href'],
        marcas,
        en['position'],
        if (!exacto) en['progression'],
      ]);
    }

    final List<Anotacion> puestos =
        await (select(anotaciones)..where(
              (Anotaciones a) =>
                  a.edicion.equals(edicion) &
                  a.tipo.equals('bookmark') &
                  a.bajaEn.isNull(),
            ))
            .get();
    final String aqui = sitio(locator);
    return puestos.any(
      (Anotacion a) =>
          sitio(jsonDecode(a.locator) as Map<String, dynamic>) == aqui,
    );
  }

  /// Una anotación nueva. Si sustituye a otra, la otra queda dada de baja: es
  /// como se edita lo que es inmutable.
  Future<void> anotar(AnotacionesCompanion nueva) => transaction(() async {
    await into(anotaciones).insert(nueva);
    final String? anterior = nueva.sustituyeA.present
        ? nueva.sustituyeA.value
        : null;
    if (anterior != null) {
      await (update(
        anotaciones,
      )..where((Anotaciones a) => a.id.equals(anterior))).write(
        AnotacionesCompanion(
          bajaEn: Value<String?>(ahoraIso()),
          pendiente: const Value<bool>(true),
        ),
      );
    }
  });

  /// Quitar es dar de baja, no borrar: la baja tiene que llegar al PC.
  Future<void> darDeBaja(String id) =>
      (update(anotaciones)..where((Anotaciones a) => a.id.equals(id))).write(
        AnotacionesCompanion(
          bajaEn: Value<String?>(ahoraIso()),
          pendiente: const Value<bool>(true),
        ),
      );

  /// Deshace [darDeBaja] mientras la persona aún puede arrepentirse.
  Future<void> recuperar(String id) =>
      (update(anotaciones)..where((Anotaciones a) => a.id.equals(id))).write(
        const AnotacionesCompanion(
          bajaEn: Value<String?>(null),
          pendiente: Value<bool>(true),
        ),
      );

  // --- Estudio -------------------------------------------------------------

  /// Todas las tarjetas, la que antes toca primero.
  Stream<List<Tarjeta>> vigilarTarjetas() =>
      (select(tarjetas)
            ..where((Tarjetas t) => t.borrada.equals(false))
            ..orderBy(<OrderClauseGenerator<Tarjetas>>[
              (Tarjetas t) => OrderingTerm.asc(t.venceEn),
              (Tarjetas t) => OrderingTerm.asc(t.id),
            ]))
          .watch();

  /// Guarda una tarjeta escrita o corregida por la persona. Con [anterior], la
  /// corrige sin tocar sus repasos.
  Future<void> guardarTarjeta({
    required String id,
    required String edicion,
    required String anverso,
    required String reverso,
    String? opciones,
    String? locator,
    Tarjeta? anterior,
  }) async {
    final String ahora = ahoraIso();
    final bool sube = await _sube(edicion);
    if (anterior != null) {
      await (update(tarjetas)..where((Tarjetas t) => t.id.equals(id))).write(
        TarjetasCompanion(
          anverso: Value<String>(anverso),
          reverso: Value<String>(reverso),
          opciones: Value<String?>(opciones),
          editadaEn: Value<String?>(ahora),
          pendiente: Value<bool>(sube),
        ),
      );
      return;
    }
    await into(tarjetas).insert(
      TarjetasCompanion.insert(
        id: id,
        edicion: Value<String?>(edicion),
        tipo: opciones == null ? 'flashcard' : 'question',
        anverso: anverso,
        reverso: reverso,
        opciones: Value<String?>(opciones),
        base: jsonEncode(<String, Object?>{
          'repeticiones': 0,
          'intervalo_dias': 0,
          'facilidad': 2.5,
          'vence_en': ahora,
          'repasada_en': null,
        }),
        venceEn: ahora,
        clase: const Value<String>('propia'),
        locator: Value<String?>(locator),
        creadaEn: Value<String?>(ahora),
        pendiente: Value<bool>(sube),
      ),
    );
  }

  /// Quita una tarjeta propia. Si el PC la conoce, se marca hasta decírselo.
  Future<void> quitarTarjeta(Tarjeta t) => transaction(() async {
    if (await _sube(t.edicion)) {
      await (update(tarjetas)..where((Tarjetas x) => x.id.equals(t.id))).write(
        const TarjetasCompanion(
          borrada: Value<bool>(true),
          pendiente: Value<bool>(true),
        ),
      );
    } else {
      await (delete(tarjetas)..where((Tarjetas x) => x.id.equals(t.id))).go();
      await (delete(
        repasos,
      )..where((Repasos r) => r.tarjeta.equals(t.id))).go();
    }
  });

  /// Deshace [quitarTarjeta] mientras la persona aún puede arrepentirse.
  Future<void> devolverTarjeta(Tarjeta t) =>
      into(tarjetas).insertOnConflictUpdate(
        t.toCompanion(false).copyWith(pendiente: Value<bool>(t.pendiente)),
      );

  /// Apunta un repaso. Los de un libro del teléfono no son para el PC.
  Future<void> repasar(String id, Tarjeta t, String calificacion) async =>
      into(repasos).insert(
        RepasosCompanion.insert(
          id: id,
          tarjeta: t.id,
          calificacion: calificacion,
          repasadoEn: ahoraIso(),
          pendiente: Value<bool>(await _sube(t.edicion)),
        ),
      );

  /// Lo más lejos que ha terminado una sesión de lectura, de 0 a 1.
  Future<double> alcance(String edicion) async {
    double lejos = 0;
    for (final Sesion s in await (select(
      sesiones,
    )..where((Sesiones x) => x.edicion.equals(edicion))).get()) {
      if (s.hasta == null) continue;
      final Map<String, dynamic> l =
          jsonDecode(s.hasta!) as Map<String, dynamic>;
      final Object? p =
          (l['locations'] as Map<String, dynamic>?)?['totalProgression'];
      if (p is num && p > lejos) lejos = p.toDouble();
    }
    return lejos;
  }

  Stream<List<Repaso>> vigilarRepasos() => select(repasos).watch();

  /// Si lo que cuelga de una edición es para el PC.
  Future<bool> _sube(String? id) async =>
      id == null || (await edicion(id))?.origen != 'telefono';

  /// Guarda lo corregido en un libro y, si es del PC, lo apunta para subirlo.
  Future<void> corregirNombres(
    Edicion e, {
    required String nombres,
    required String id,
    required String nombre,
    required String cambio,
  }) => transaction(() async {
    await (update(ediciones)..where((Ediciones x) => x.id.equals(e.id))).write(
      EdicionesCompanion(nombres: Value<String>(nombres)),
    );
    if (e.origen == 'pc') {
      await into(cambiosDeNombres).insert(
        CambiosDeNombresCompanion.insert(
          id: id,
          edicion: e.id,
          nombre: nombre,
          cambio: cambio,
        ),
      );
    }
  });

  Future<List<Repaso>> repasosDe(String tarjeta) =>
      (select(repasos)
            ..where((Repasos r) => r.tarjeta.equals(tarjeta))
            ..orderBy(<OrderClauseGenerator<Repasos>>[
              (Repasos r) => OrderingTerm.asc(r.repasadoEn),
              (Repasos r) => OrderingTerm.asc(r.id),
            ]))
          .get();

  Stream<List<Nota>> vigilarNotas() =>
      (select(notas)..orderBy(<OrderClauseGenerator<Notas>>[
            (Notas n) => OrderingTerm.desc(n.actualizadaEn),
          ]))
          .watch();

  Stream<List<Sesion>> vigilarSesiones() => select(sesiones).watch();

  Stream<List<Palabra>> vigilarVocabulario() =>
      (select(vocabulario)..orderBy(<OrderClauseGenerator<Vocabulario>>[
            (Vocabulario v) => OrderingTerm.desc(v.creadaEn),
          ]))
          .watch();
}

/// El instante en ISO-8601 UTC con milisegundos, el formato del PC: con los
/// microsegundos que añade Dart, el PC lo rechaza, y ordenarlos como texto
/// dejaría de ser ordenarlos en el tiempo.
String ahoraIso() => isoDe(DateTime.now());

String isoDe(DateTime t) {
  final DateTime u = t.toUtc();
  String d(int n, [int w = 2]) => n.toString().padLeft(w, '0');
  return '${d(u.year, 4)}-${d(u.month)}-${d(u.day)}T${d(u.hour)}:'
      '${d(u.minute)}:${d(u.second)}.${d(u.millisecond, 3)}Z';
}

/// Lee una lista JSON guardada en una columna, o una lista vacía.
List<dynamic> listaJson(String? texto) {
  if (texto == null || texto.isEmpty) {
    return const <dynamic>[];
  }
  try {
    final Object? v = jsonDecode(texto);
    return v is List<dynamic> ? v : const <dynamic>[];
  } catch (_) {
    return const <dynamic>[];
  }
}
