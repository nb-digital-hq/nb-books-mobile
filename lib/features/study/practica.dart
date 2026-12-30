import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../core/motor/motor.dart';
import '../../data/db/database.dart';
import '../library/application/biblioteca.dart';
import '../profile/perfil.dart';

/// Cuántas tarjetas entran en una sesión. Con más, se ofrece seguir al terminar.
const int kPorSesion = 50;

/// Cuántos días enseña la gráfica de repasos y cuántos se adelantan, como el PC.
const int kDiasDeProgreso = 28;
const int kDiasPorVenir = 7;

/// A partir de cuántos días de intervalo una tarjeta se da por sabida.
const int kDiasDeSabida = 21;

/// De cuántos pasajes marcados se parte para los retos, y cuántos se piden.
const int kPasajesDePartida = 400;
const int kRetosPorTanda = 10;

/// Lo que admite un campo de una tarjeta propia; lo mismo que comprueba el PC.
const int kMaximoDeCampo = 600;

final StreamProvider<List<Tarjeta>> tarjetasProvider =
    StreamProvider<List<Tarjeta>>(
      (Ref ref) => ref.watch(databaseProvider).vigilarTarjetas(),
    );

final StreamProvider<List<Repaso>> repasosProvider =
    StreamProvider<List<Repaso>>(
      (Ref ref) => ref.watch(databaseProvider).vigilarRepasos(),
    );

/// Se invalida al volver a la app: lo que toca depende de la hora, y con la app
/// guardada de un día para otro la base no avisa de nada.
final Provider<DateTime> _alVolver = Provider<DateTime>((Ref ref) {
  final AppLifecycleListener oyente = AppLifecycleListener(
    onResume: ref.invalidateSelf,
  );
  ref.onDispose(oyente.dispose);
  return DateTime.now();
});

/// Las tarjetas que tocan ahora, la que antes tocaba primero.
final Provider<List<Tarjeta>> pendientesProvider = Provider<List<Tarjeta>>((
  Ref ref,
) {
  ref.watch(_alVolver);
  final String ahora = ahoraIso();
  return <Tarjeta>[
    for (final Tarjeta t
        in ref.watch(tarjetasProvider).value ?? const <Tarjeta>[])
      if (t.venceEn.compareTo(ahora) <= 0) t,
  ];
});

final Provider<Progreso> progresoProvider = Provider<Progreso>((Ref ref) {
  ref.watch(_alVolver);
  return calcularProgreso(
    tarjetas: ref.watch(tarjetasProvider).value ?? const <Tarjeta>[],
    repasos: ref.watch(repasosProvider).value ?? const <Repaso>[],
  );
});

/// Los repasos de un día y los que se recordaron.
typedef DiaDeRepasos = ({DateTime dia, int repasos, int recordados});

/// Cuántas tarjetas tocan un día.
typedef DiaPorVenir = ({DateTime dia, int tarjetas});

/// Lo que se lleva andado en Estudio. Cuenta lo hecho, no lo que falta: un día
/// sin repasar es un hueco en la gráfica, sin más.
@immutable
class Progreso {
  const Progreso({
    required this.dias,
    required this.porVenir,
    required this.nuevas,
    required this.aprendiendo,
    required this.sabidas,
  });

  final List<DiaDeRepasos> dias;

  /// Hoy y los seis siguientes. Lo atrasado cuenta como de hoy.
  final List<DiaPorVenir> porVenir;
  final int nuevas;
  final int aprendiendo;
  final int sabidas;

  int get total => nuevas + aprendiendo + sabidas;
  int get repasos =>
      dias.fold<int>(0, (int n, DiaDeRepasos d) => n + d.repasos);
  int get recordados =>
      dias.fold<int>(0, (int n, DiaDeRepasos d) => n + d.recordados);
}

DateTime _dia(DateTime t) {
  final DateTime l = t.toLocal();
  return DateTime(l.year, l.month, l.day);
}

Progreso calcularProgreso({
  required List<Tarjeta> tarjetas,
  required List<Repaso> repasos,
  DateTime? ahora,
}) {
  final DateTime hoy = _dia(ahora ?? DateTime.now());
  // Con el constructor y no sumando 24 horas: el día del cambio de hora no las
  // tiene.
  DateTime a(int dias) => DateTime(hoy.year, hoy.month, hoy.day + dias);

  final Map<DateTime, (int, int)> hechos = <DateTime, (int, int)>{};
  for (final Repaso r in repasos) {
    final DateTime? t = DateTime.tryParse(r.repasadoEn);
    if (t == null) continue;
    final (int n, int bien) = hechos[_dia(t)] ?? (0, 0);
    hechos[_dia(t)] = (n + 1, bien + (r.calificacion == 'again' ? 0 : 1));
  }
  final Map<DateTime, int> tocan = <DateTime, int>{};
  int nuevas = 0;
  int aprendiendo = 0;
  int sabidas = 0;
  for (final Tarjeta t in tarjetas) {
    if (t.repasadaEn == null) {
      nuevas++;
    } else if (t.intervaloDias < kDiasDeSabida) {
      aprendiendo++;
    } else {
      sabidas++;
    }
    final DateTime? vence = DateTime.tryParse(t.venceEn);
    if (vence == null) continue;
    final DateTime d = _dia(vence).isBefore(hoy) ? hoy : _dia(vence);
    tocan[d] = (tocan[d] ?? 0) + 1;
  }
  return Progreso(
    dias: <DiaDeRepasos>[
      for (int i = 1 - kDiasDeProgreso; i <= 0; i++)
        (
          dia: a(i),
          repasos: hechos[a(i)]?.$1 ?? 0,
          recordados: hechos[a(i)]?.$2 ?? 0,
        ),
    ],
    porVenir: <DiaPorVenir>[
      for (int i = 0; i < kDiasPorVenir; i++)
        (dia: a(i), tarjetas: tocan[a(i)] ?? 0),
    ],
    nuevas: nuevas,
    aprendiendo: aprendiendo,
    sabidas: sabidas,
  );
}

/// Los minutos que se tarda, a unos doce segundos por tarjeta. Nunca menos de
/// uno.
int minutosDeRepaso(int tarjetas) => max(1, (tarjetas * 12 / 60).round());

// --- La sesión -------------------------------------------------------------

/// Una tarjeta en la cola. Si [repite], ya salió antes y su respuesta no se
/// apunta.
typedef Turno = ({Tarjeta tarjeta, bool repite});

/// La cola de una sesión de repaso.
///
/// Lo que no se recuerda vuelve al final de la misma sesión, para no irse con la
/// duda, pero solo la primera respuesta se apunta: es la que dice si se
/// recordaba. Apuntar la segunda alargaría el intervalo de algo que se acaba de
/// leer.
@immutable
class SesionDeRepaso {
  SesionDeRepaso.empezar(List<Tarjeta> tarjetas)
    : cola = <Turno>[
        for (final Tarjeta t in tarjetas) (tarjeta: t, repite: false),
      ],
      total = tarjetas.length,
      respondidas = 0,
      recordadas = 0;

  const SesionDeRepaso._(
    this.cola,
    this.total,
    this.respondidas,
    this.recordadas,
  );

  final List<Turno> cola;

  /// Cuántas tarjetas distintas tenía al empezar.
  final int total;
  final int respondidas;
  final int recordadas;

  Turno? get turno => cola.firstOrNull;

  SesionDeRepaso responder(String nota) {
    final Turno? t = turno;
    if (t == null) return this;
    final bool olvidada = nota == 'again';
    return SesionDeRepaso._(
      <Turno>[
        ...cola.skip(1),
        if (olvidada) (tarjeta: t.tarjeta, repite: true),
      ],
      total,
      respondidas + (t.repite ? 0 : 1),
      recordadas + (t.repite || olvidada ? 0 : 1),
    );
  }
}

/// Las opciones de una tarjeta de elegir y cuál es la correcta, o null si es de
/// pregunta y respuesta.
({List<String> opciones, int correcta})? opcionesDe(Tarjeta t) {
  if (t.opciones == null) return null;
  try {
    final Map<String, dynamic> m =
        jsonDecode(t.opciones!) as Map<String, dynamic>;
    final List<String> lista = (m['options'] as List<dynamic>).cast<String>();
    final int correcta = (m['correct'] as num).toInt();
    return correcta >= 0 && correcta < lista.length
        ? (opciones: lista, correcta: correcta)
        : null;
  } catch (_) {
    // Con las opciones ilegibles queda la pregunta con su respuesta detrás.
    return null;
  }
}

// --- Escribir una tarjeta --------------------------------------------------

enum FalloDeTarjeta { faltanCampos, faltanOpciones, seContesta }

const Map<String, String> _tildes = <String, String>{
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ñ': 'n',
  'ç': 'c',
};

/// Un texto en minúsculas y sin tildes, letra por letra.
String quitarTildes(String texto) =>
    texto.toLowerCase().split('').map((String c) => _tildes[c] ?? c).join();

/// Un texto sin mayúsculas, tildes ni signos, para comparar.
String llano(String texto) => quitarTildes(texto)
    .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Qué le falta a una tarjeta para guardarse: las reglas que comprueba el PC al
/// recibirla, dichas antes para poder explicarlas.
FalloDeTarjeta? revisarTarjeta(
  String pregunta,
  String respuesta,
  List<String>? opciones,
  int correcta,
) {
  if (pregunta.trim().isEmpty) return FalloDeTarjeta.faltanCampos;
  if (opciones != null) {
    final List<String> llenas = opciones
        .where((String o) => o.trim().isNotEmpty)
        .toList();
    final bool vale =
        llenas.length >= 3 &&
        llenas.map(llano).toSet().length == llenas.length &&
        opciones[correcta].trim().isNotEmpty;
    return vale ? null : FalloDeTarjeta.faltanOpciones;
  }
  if (respuesta.trim().isEmpty) return FalloDeTarjeta.faltanCampos;
  return llano(pregunta) == llano(respuesta) ? FalloDeTarjeta.seContesta : null;
}

// --- Los retos -------------------------------------------------------------

@immutable
class Reto {
  const Reto({
    required this.clase,
    required this.texto,
    required this.termino,
    required this.opciones,
    required this.correcta,
    required this.titulo,
    required this.edicion,
    required this.locator,
  });

  factory Reto.de(Map<String, dynamic> m) => Reto(
    clase: m['kind'] as String,
    texto: m['text'] as String,
    termino: m['term'] as String?,
    opciones: (m['options'] as List<dynamic>).cast<String>(),
    correcta: (m['correct'] as num).toInt(),
    titulo: m['title'] as String,
    edicion: m['fileId'] as String?,
    locator: m['locator'] as Map<String, dynamic>?,
  );

  /// `completar`, `libro` o `palabra`.
  final String clase;
  final String texto;
  final String? termino;
  final List<String> opciones;
  final int correcta;

  /// Se enseña después de responder.
  final String titulo;

  /// La edición donde está, si se puede abrir en el teléfono.
  final String? edicion;
  final Map<String, dynamic>? locator;
}

/// Con qué se componen los retos: lo marcado, los libros tocados y las palabras
/// consultadas. Componerlos es del motor, el mismo del PC.
Map<String, Object?> entradaDeRetos({
  required List<Edicion> ediciones,
  required List<Anotacion> anotaciones,
  required List<Sesion> sesiones,
  required List<Tarjeta> tarjetas,
}) {
  final Map<String, Edicion> porId = <String, Edicion>{
    for (final Edicion e in ediciones) e.id: e,
  };
  // Dos ediciones de la misma obra no pueden salir como dos libros distintos.
  String obra(Edicion e) => llano(e.titulo);
  String? abrible(Edicion e) => e.ruta == null ? null : e.id;

  final List<Map<String, Object?>> pasajes = <Map<String, Object?>>[];
  for (final Anotacion a in anotaciones) {
    if (pasajes.length >= kPasajesDePartida) break;
    final Edicion? e = porId[a.edicion];
    if (e == null ||
        !const <String>{'highlight', 'underline', 'note'}.contains(a.tipo)) {
      continue;
    }
    final Map<String, dynamic> l =
        jsonDecode(a.locator) as Map<String, dynamic>;
    final Object? cita = (l['text'] as Map<String, dynamic>?)?['highlight'];
    if (cita is! String) continue;
    pasajes.add(<String, Object?>{
      'texto': cita,
      'titulo': e.titulo,
      'obra': obra(e),
      'archivo': abrible(e),
      'locator': l,
    });
  }
  final Set<String> tocadas = <String>{
    for (final Sesion s in sesiones) s.edicion,
    for (final Anotacion a in anotaciones) a.edicion,
  };
  final Map<String, String> titulos = <String, String>{
    for (final Edicion e in ediciones)
      if (tocadas.contains(e.id)) obra(e): e.titulo,
  };
  return <String, Object?>{
    'pasajes': pasajes,
    'titulos': <List<String>>[
      for (final String o in titulos.keys.toList()..sort())
        <String>[o, titulos[o]!],
    ],
    'definiciones': <Map<String, Object?>>[
      for (final Tarjeta t
          in tarjetas
              .where(
                (Tarjeta t) =>
                    t.clase == 'vocabulario' && t.tipo == 'flashcard',
              )
              .take(kPasajesDePartida))
        if (porId[t.edicion] case final Edicion e)
          <String, Object?>{
            'anverso': t.anverso,
            'reverso': t.reverso,
            'titulo': e.titulo,
            'archivo': abrible(e),
            'locator': t.locator == null ? null : jsonDecode(t.locator!),
          },
    ],
  };
}

/// Una tanda de retos, distinta en cada llamada.
Future<List<Reto>> pedirRetos(AppDatabase db) async {
  final List<Map<String, dynamic>> lista = await Motor.retos(
    entradaDeRetos(
      ediciones: await db.vigilarEdiciones().first,
      anotaciones: await db.vigilarTodasLasAnotaciones().first,
      sesiones: await db.vigilarSesiones().first,
      tarjetas: await db.vigilarTarjetas().first,
    ),
    semilla: Random().nextInt(0x7fffffff),
    limite: kRetosPorTanda,
  );
  return lista.map(Reto.de).toList();
}

/// La tanda que Hoy ofrece. Se rehace cuando cambia lo marcado o las tarjetas.
final FutureProvider<List<Reto>> retosProvider = FutureProvider<List<Reto>>((
  Ref ref,
) async {
  ref.watch(
    edicionesProvider.select((AsyncValue<List<Edicion>> v) => v.value?.length),
  );
  ref.watch(
    todasLasAnotacionesProvider.select(
      (AsyncValue<List<Anotacion>> v) => v.value?.length,
    ),
  );
  ref.watch(
    tarjetasProvider.select((AsyncValue<List<Tarjeta>> v) => v.value?.length),
  );
  return pedirRetos(ref.watch(databaseProvider));
});
