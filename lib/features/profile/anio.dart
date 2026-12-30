import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../data/db/database.dart';
import '../library/application/biblioteca.dart' show autoresDe, progresionDe;
import 'perfil.dart' show kTerminado, segundosDeSesion;

/// Cuántos terminados se enseñan, los más recientes.
const int kMaximoDeTerminados = 60;

typedef LibroDelAnio = ({Edicion edicion, int minutos, DateTime? terminado});
typedef FraseDelAnio = ({String texto, String de});

/// Un año de lectura, contado con lo que ya está en el teléfono.
@immutable
class AnioDeLectura {
  const AnioDeLectura({
    required this.anio,
    required this.anios,
    required this.dias,
    required this.minutos,
    required this.diasConLectura,
    required this.libros,
    required this.terminados,
    required this.conMasTiempo,
    required this.autor,
    required this.mejorDia,
    required this.mejorHora,
    required this.mejorDiaDeSemana,
    required this.pasajes,
    required this.notas,
    required this.palabras,
    required this.escuchados,
    required this.frases,
  });

  final int anio;

  /// Los años con alguna sesión, del más reciente al más antiguo.
  final List<int> anios;

  /// Minutos de cada día, del 1 de enero al 31 de diciembre.
  final List<int> dias;
  final int minutos;
  final int diasConLectura;

  /// Libros en los que se leyó algo.
  final int libros;

  /// En el orden en que se terminaron.
  final List<LibroDelAnio> terminados;
  final LibroDelAnio? conMasTiempo;
  final ({String nombre, int minutos})? autor;
  final ({DateTime dia, int minutos})? mejorDia;

  /// De 0 a 23.
  final int? mejorHora;

  /// De 0 (lunes) a 6.
  final int? mejorDiaDeSemana;
  final int pasajes;
  final int notas;
  final int palabras;

  /// Audiolibros escuchados hasta el final.
  final int escuchados;

  /// Lo marcado ese año que se sostiene solo.
  final List<FraseDelAnio> frases;
}

int? _mayor(List<int> casillas) {
  int? mejor;
  for (final (int i, int s) in casillas.indexed) {
    // Menos de medio minuto se enseñaría como cero.
    if (s >= 30 && (mejor == null || s > casillas[mejor])) mejor = i;
  }
  return mejor;
}

/// Cuántos días van de [a] a [b], sin que el cambio de hora quite uno.
int _diasEntre(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// El año pedido, o el más reciente con lectura si no se dice cuál.
AnioDeLectura calcularAnio({
  required List<Edicion> ediciones,
  required List<Posicion> posiciones,
  required List<Sesion> sesiones,
  required List<Anotacion> anotaciones,
  required List<Palabra> vocabulario,
  List<Audiolibro> audiolibros = const <Audiolibro>[],
  int? anio,
  DateTime? ahora,
}) {
  final Map<String, Edicion> porId = <String, Edicion>{
    for (final Edicion e in ediciones) e.id: e,
  };
  final List<(Sesion, DateTime)> conFecha = <(Sesion, DateTime)>[
    for (final Sesion s in sesiones)
      if (porId.containsKey(s.edicion))
        if (DateTime.tryParse(s.inicio)?.toLocal() case final DateTime d)
          (s, d),
  ];
  final List<int> anios = <int>{
    for (final (_, DateTime d) in conFecha) d.year,
  }.toList()..sort((int a, int b) => b - a);
  final int year =
      anio ?? anios.firstOrNull ?? (ahora ?? DateTime.now()).toLocal().year;
  final DateTime enero = DateTime(year);
  bool delAnio(String iso) => DateTime.tryParse(iso)?.toLocal().year == year;

  final List<int> porDia = List<int>.filled(
    _diasEntre(enero, DateTime(year + 1)),
    0,
  );
  final List<int> porHora = List<int>.filled(24, 0);
  final List<int> porSemana = List<int>.filled(7, 0);
  final Map<String, int> porLibro = <String, int>{};
  final Map<String, int> porAutor = <String, int>{};
  final Set<int> conLectura = <int>{};
  int total = 0;
  for (final (Sesion s, DateTime d) in conFecha) {
    if (d.year != year) continue;
    final int seg = segundosDeSesion(s);
    final int dia = _diasEntre(enero, d);
    conLectura.add(dia);
    porDia[dia] += seg;
    porHora[d.hour] += seg;
    porSemana[d.weekday - 1] += seg;
    porLibro[s.edicion] = (porLibro[s.edicion] ?? 0) + seg;
    for (final String a in listaJson(
      porId[s.edicion]!.autores,
    ).whereType<String>().toSet()) {
      porAutor[a] = (porAutor[a] ?? 0) + seg;
    }
    total += seg;
  }

  // Cuándo se terminó cada libro: la primera vez que se llegó al final. Volver a
  // abrirlo después no lo cambia.
  final Map<String, DateTime> finales = <String, DateTime>{};
  void alFinal(String edicion, String? locator, String cuando) {
    final DateTime? d = DateTime.tryParse(cuando)?.toLocal();
    if (d == null ||
        locator == null ||
        !porId.containsKey(edicion) ||
        (progresionDe(locator) ?? 0) < kTerminado) {
      return;
    }
    final DateTime? antes = finales[edicion];
    if (antes == null || d.isBefore(antes)) finales[edicion] = d;
  }

  for (final Sesion s in sesiones) {
    alFinal(s.edicion, s.hasta, s.fin ?? s.inicio);
  }
  for (final Posicion p in posiciones) {
    alFinal(p.edicion, p.locator, p.actualizadoEn);
  }
  int minutosDe(int segundos) => (segundos / 60).round();
  LibroDelAnio libro(String id) => (
    edicion: porId[id]!,
    minutos: minutosDe(porLibro[id] ?? 0),
    terminado: finales[id],
  );
  final List<LibroDelAnio> terminados =
      <LibroDelAnio>[
        for (final MapEntry<String, DateTime> f in finales.entries)
          if (f.value.year == year) libro(f.key),
      ]..sort((LibroDelAnio a, LibroDelAnio b) {
        final int n = a.terminado!.compareTo(b.terminado!);
        return n != 0 ? n : a.edicion.titulo.compareTo(b.edicion.titulo);
      });

  String? masAlto(Map<String, int> m) {
    final List<MapEntry<String, int>> l =
        m.entries.where((MapEntry<String, int> e) => e.value >= 30).toList()
          ..sort(
            (MapEntry<String, int> a, MapEntry<String, int> b) =>
                b.value != a.value ? b.value - a.value : a.key.compareTo(b.key),
          );
    return l.firstOrNull?.key;
  }

  final String? elLibro = masAlto(porLibro);
  final String? elAutor = masAlto(porAutor);
  final int? elDia = _mayor(porDia);
  final List<Anotacion> marcadas = <Anotacion>[
    for (final Anotacion a in anotaciones)
      if (porId.containsKey(a.edicion) && delAnio(a.creadaEn)) a,
  ];
  bool esPasaje(Anotacion a) => a.tipo == 'highlight' || a.tipo == 'underline';
  return AnioDeLectura(
    anio: year,
    anios: anios,
    // Un día con lectura se ve aunque no llegue al minuto: también cuenta en el total.
    dias: <int>[
      for (final (int i, int seg) in porDia.indexed)
        conLectura.contains(i) ? math.max(1, minutosDe(seg)) : 0,
    ],
    minutos: minutosDe(total),
    diasConLectura: conLectura.length,
    libros: porLibro.length,
    terminados: terminados,
    conMasTiempo: elLibro == null ? null : libro(elLibro),
    autor: elAutor == null
        ? null
        : (nombre: elAutor, minutos: minutosDe(porAutor[elAutor]!)),
    mejorDia: elDia == null
        ? null
        : (
            dia: DateTime(year, 1, 1 + elDia),
            minutos: minutosDe(porDia[elDia]),
          ),
    mejorHora: _mayor(porHora),
    mejorDiaDeSemana: _mayor(porSemana),
    pasajes: marcadas.where(esPasaje).length,
    notas: marcadas.where((Anotacion a) => a.tipo == 'note').length,
    palabras: vocabulario.where((Palabra v) => delAnio(v.creadaEn)).length,
    // Libros, no audios: varios capítulos sueltos de uno cuentan una vez.
    escuchados: <String>{
      for (final Audiolibro a in audiolibros)
        if (a.terminado && delAnio(a.escuchadoEn ?? '')) a.edicion,
    }.length,
    frases: <FraseDelAnio>[
      for (final Anotacion a in marcadas.where(esPasaje).take(200))
        if (_frase(a) case final String texto)
          (
            texto: texto,
            de: <String>[
              porId[a.edicion]!.titulo,
              autoresDe(porId[a.edicion]!),
            ].where((String s) => s.isNotEmpty).join(' · '),
          ),
    ],
  );
}

/// La cita de una anotación, si mide lo que una frase que se entiende sola.
String? _frase(Anotacion a) {
  final Object? cita =
      ((jsonDecode(a.locator) as Map<String, dynamic>)['text']
          as Map<String, dynamic>?)?['highlight'];
  if (cita is! String) return null;
  final String limpia = cita.split(RegExp(r'\s+')).join(' ').trim();
  return limpia.runes.length >= 30 && limpia.runes.length <= 220
      ? limpia
      : null;
}

/// Un día en el calendario: en qué columna y fila cae, y lo intenso que fue.
typedef Casilla = ({int semana, int fila, int nivel, int minutos});

/// Los días de un año colocados por semanas, con el lunes arriba.
///
/// Los niveles se reparten por cuartos de los días **leídos**, no del máximo: una
/// tarde de seis horas no puede dejar el resto del año del mismo color apagado.
List<Casilla> casillasDe(int anio, List<int> dias) {
  final List<int> leidos = dias.where((int m) => m > 0).toList()..sort();
  int corte(double q) =>
      leidos.isEmpty ? 0 : leidos[((leidos.length - 1) * q).floor()];
  final (int bajo, int medio, int alto) = (corte(.25), corte(.5), corte(.75));
  final int primero = DateTime(anio).weekday - 1;
  return <Casilla>[
    for (final (int i, int m) in dias.indexed)
      (
        semana: (primero + i) ~/ 7,
        fila: (primero + i) % 7,
        nivel: m <= 0
            ? 0
            : m > alto
            ? 4
            : m > medio
            ? 3
            : m > bajo
            ? 2
            : 1,
        minutos: m,
      ),
  ];
}
