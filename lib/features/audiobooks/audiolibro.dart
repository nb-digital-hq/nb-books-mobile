import 'dart:convert';
import 'dart:math' as math;

import '../../core/i18n/i18n.dart';

/// Un trozo del audio, con su principio y su final en milisegundos.
abstract interface class Tramo {
  int get desdeMs;
  int get hastaMs;
}

class Capitulo implements Tramo {
  const Capitulo(this.titulo, this.desdeMs, this.hastaMs);
  final String titulo;
  @override
  final int desdeMs;
  @override
  final int hastaMs;
}

class Frase implements Tramo {
  const Frase(
    this.texto,
    this.desdeMs,
    this.hastaMs, {
    required this.abre,
    this.caracter,
  });
  final String texto;
  @override
  final int desdeMs;
  @override
  final int hastaMs;

  /// Si empieza un párrafo del libro.
  final bool abre;

  /// Dónde cae en su archivo del libro, si el PC lo sabe.
  final int? caracter;
}

/// Lo que permite seguir un audiolibro: se guarda con él al descargarlo.
class DetalleDeAudiolibro {
  const DetalleDeAudiolibro({
    this.capitulos = const <Capitulo>[],
    this.frases = const <Frase>[],
    this.marcas = const <({int desdeMs, Map<String, dynamic> locator})>[],
  });

  factory DetalleDeAudiolibro.de(String json) {
    final Map<String, dynamic> j = jsonDecode(json) as Map<String, dynamic>;
    List<dynamic> l(String k) => j[k] as List<dynamic>? ?? const <dynamic>[];
    return DetalleDeAudiolibro(
      capitulos: <Capitulo>[
        for (final dynamic c in l('capitulos'))
          if (c case {
            'titulo': final String t,
            'desde_ms': final num d,
            'hasta_ms': final num h,
          })
            Capitulo(tituloDeCapitulo(t), d.toInt(), h.toInt()),
      ],
      frases: <Frase>[
        for (final dynamic f in l('frases'))
          if (f case [
            final num d,
            final num h,
            final String t,
            final bool abre,
            ...final List<dynamic> resto,
          ])
            Frase(
              t,
              d.toInt(),
              h.toInt(),
              abre: abre,
              caracter: resto.firstOrNull is int ? resto.first as int : null,
            ),
      ],
      marcas: <({int desdeMs, Map<String, dynamic> locator})>[
        for (final dynamic m in l('marcas'))
          if (m case {
            'desde_ms': final num d,
            'locator': final Map<String, dynamic> loc,
          })
            (desdeMs: d.toInt(), locator: loc),
      ],
    );
  }

  final List<Capitulo> capitulos;
  final List<Frase> frases;
  final List<({int desdeMs, Map<String, dynamic> locator})> marcas;

  /// La posición del libro donde suena [ms]: la frase si se sabe, y si no su
  /// marca, que puede haber empezado minuto y medio antes.
  Map<String, dynamic>? locatorEn(int ms) {
    Map<String, dynamic>? ultimo;
    for (final ({int desdeMs, Map<String, dynamic> locator}) m in marcas) {
      if (m.desdeMs > ms && ultimo != null) break;
      ultimo = m.locator;
    }
    final int i = tramoEn(frases, ms);
    if (ultimo == null || i < 0 || frases[i].caracter == null) return ultimo;
    return <String, dynamic>{
      ...ultimo,
      'locations': <String, dynamic>{
        ...?ultimo['locations'] as Map<String, dynamic>?,
        'fragments': <String>['#char=${frases[i].caracter}'],
      },
      'text': <String, dynamic>{'highlight': frases[i].texto},
    };
  }

  /// Las frases por párrafos, con el índice de la primera de cada uno.
  List<({int primera, List<Frase> frases})> get parrafos {
    final List<({int primera, List<Frase> frases})> salida =
        <({int primera, List<Frase> frases})>[];
    for (final (int i, Frase f) in frases.indexed) {
      if (salida.isEmpty || f.abre) {
        salida.add((primera: i, frases: <Frase>[f]));
      } else {
        salida.last.frases.add(f);
      }
    }
    return salida;
  }
}

/// El tramo que suena en [ms], o -1. Van en orden y son miles: búsqueda binaria.
int tramoEn(List<Tramo> tramos, int ms) {
  int bajo = 0;
  int alto = tramos.length - 1;
  while (bajo <= alto) {
    final int medio = (bajo + alto) >> 1;
    final Tramo t = tramos[medio];
    if (ms < t.desdeMs) {
      alto = medio - 1;
    } else if (ms >= t.hastaMs) {
      bajo = medio + 1;
    } else {
      return medio;
    }
  }
  return -1;
}

/// `1:02:09`, o `2:09` si no llega a la hora.
String reloj(int ms) {
  final int total = math.max(0, ms ~/ 1000);
  final int h = total ~/ 3600;
  final int m = (total % 3600) ~/ 60;
  final String s = '${total % 60}'.padLeft(2, '0');
  return h > 0 ? '$h:${'$m'.padLeft(2, '0')}:$s' : '$m:$s';
}

final RegExp _pegado = RegExp(
  r'''^.+[.!?”"'’\])]\s+((?:chapter|cap[ií]tulo)\s+(?:[ivxlcdm]+|\d+))\.?$''',
  caseSensitive: false,
);

/// El título de un capítulo sin el pie de ilustración que se le pegó al índice, como
/// en NB Books. Si no acaba en el capítulo se deja como está: no se adivina.
String tituloDeCapitulo(String titulo) {
  final String limpio = titulo.replaceAll(RegExp(r'\s+'), ' ').trim();
  return _pegado.firstMatch(limpio)?.group(1) ?? limpio;
}

/// A dónde va el botón de capítulo. Volver lleva primero al principio del que suena.
int? destinoDeCapitulo(List<Capitulo> capitulos, int ms, int pasos) {
  if (capitulos.isEmpty) return null;
  final int i = tramoEn(capitulos, ms);
  if (pasos < 0 && i >= 0 && ms - capitulos[i].desdeMs > 4000) {
    return capitulos[i].desdeMs;
  }
  final int otro = math.max(0, i + pasos);
  return otro < capitulos.length ? capitulos[otro].desdeMs : null;
}

/// Lo que tarda en apagarse la voz: cortarla en seco despierta.
const int kApagadoMs = 12000;

double volumenAlDormir(int quedanMs) => (quedanMs / kApagadoMs).clamp(0, 1);

const List<double> kVelocidades = <double>[
  0.75,
  0.9,
  1,
  1.1,
  1.25,
  1.5,
  1.75,
  2,
];

const List<int> kMinutosDeSueno = <int>[10, 15, 30, 45, 60, 90];

/// `1,25x`, con la coma o el punto del idioma.
String velocidadLegible(double v) {
  final String n = v == v.roundToDouble() ? '${v.round()}' : '$v';
  return '${idiomaActivo == Idioma.en ? n : n.replaceAll('.', ',')}x';
}
