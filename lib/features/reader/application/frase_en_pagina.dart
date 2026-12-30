/// Dónde cae en una página pintada como imagen la frase que dice la voz.
library;

import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan;

/// Un tramo de la capa de texto, normalmente un renglón. [caja] va de 0 a 1 sobre la
/// página, con el origen arriba a la izquierda.
typedef Tramo = ({String texto, Rect caja});

/// Los tramos de lo que devuelve el motor.
List<Tramo> tramosDe(Map<String, dynamic> capa) => <Tramo>[
  for (final Map<String, dynamic> s
      in (capa['spans'] as List<dynamic>? ?? const <dynamic>[])
          .cast<Map<String, dynamic>>())
    (
      texto: s['text'] as String,
      caja: Rect.fromLTWH(
        (s['x'] as num).toDouble(),
        (s['y'] as num).toDouble(),
        (s['width'] as num).toDouble(),
        (s['height'] as num).toDouble(),
      ),
    ),
];

/// El texto de una página, con los renglones seguidos en una línea y un salto solo donde
/// acaba un párrafo, un título o un pie de lámina. Con el salto de cada renglón, uno que
/// empieza por un nombre propio partía la frase. Es la misma regla que en el PC
/// (`src/lib/voz/frases.ts`).
String textoCorrido(List<Tramo> tramos) {
  final List<Tramo> llenos = tramos
      .where((Tramo t) => t.texto.trim().isNotEmpty)
      .toList();
  double corte(Iterable<double> n, double parte) {
    final List<double> orden = n.toList()..sort();
    return orden.isEmpty ? 0 : orden[((orden.length - 1) * parte).floor()];
  }

  final double normal = corte(llenos.map((Tramo t) => t.caja.height), 0.5);
  bool titulo(Tramo t) =>
      t.caja.height > normal * 1.25 && t.texto.trim().length > 2;
  double baja(int i) => llenos[i].caja.top - llenos[i - 1].caja.top;
  // El interlineado es de los huecos pequeños: los grandes separan párrafos.
  final double paso = corte(<double>[
    for (int i = 1; i < llenos.length; i++)
      if (baja(i) > normal / 2) baja(i),
  ], 0.25);
  final StringBuffer todo = StringBuffer();
  for (final (int i, Tramo t) in llenos.indexed) {
    final String texto = t.texto.trim();
    if (i > 0) {
      final bool aparte =
          titulo(t) != titulo(llenos[i - 1]) ||
          (paso > 0 && baja(i) > paso * 1.35 && !_minuscula.hasMatch(texto));
      todo.write(aparte ? '\n' : ' ');
    }
    todo.write(texto);
  }
  // Una palabra cortada a final de renglón se dice entera.
  return todo.toString().replaceAllMapped(_cortada, (Match m) => m[1]!);
}

final RegExp _cortada = RegExp(r'(\p{L})[-\u00AD] (?=\p{Ll})', unicode: true);
final RegExp _minuscula = RegExp(r'^\p{Ll}', unicode: true);

/// Va marcando frases en una página, cada una a partir de la anterior: la misma frase
/// repetida más abajo no se confunde con la primera.
class FraseEnPagina {
  FraseEnPagina(this._tramos) {
    for (int t = 0; t < _tramos.length; t++) {
      final String texto = _tramos[t].texto;
      for (int i = 0; i < texto.length; i++) {
        if (_cuenta(texto[i])) {
          _letras.write(texto[i]);
          _sitios.add((t, i));
        }
      }
    }
    _hilo = _letras.toString();
  }

  final List<Tramo> _tramos;
  final StringBuffer _letras = StringBuffer();
  final List<(int, int)> _sitios = <(int, int)>[];
  late final String _hilo;
  int _desde = 0;

  /// Los espacios y los guiones cambian al partir renglones: se busca sin ellos.
  static final RegExp _sobra = RegExp(r'[\s\-\u00AD\u2010\u2011]');
  static bool _cuenta(String letra) => !_sobra.hasMatch(letra);

  /// Las cajas de [frase], una por renglón, o ninguna si no está en la página.
  List<Rect> marcar(String frase) {
    final String buscada = frase.replaceAll(_sobra, '');
    if (buscada.isEmpty) return const <Rect>[];
    int en = _hilo.indexOf(buscada, _desde);
    if (en < 0) en = _hilo.indexOf(buscada);
    if (en < 0) return const <Rect>[];
    _desde = en + buscada.length;

    final List<Rect> cajas = <Rect>[];
    for (int k = en; k < _desde;) {
      final (int t, int primera) = _sitios[k];
      int ultima = primera;
      while (k < _desde && _sitios[k].$1 == t) {
        ultima = _sitios[k++].$2;
      }
      final Rect r = _parte(_tramos[t], primera, ultima + 1);
      final Rect? previa = cajas.lastOrNull;
      if (previa != null && _mismoRenglon(previa, r)) {
        cajas.last = previa.expandToInclude(r);
      } else {
        cajas.add(r);
      }
    }
    return cajas;
  }

  static bool _mismoRenglon(Rect a, Rect b) =>
      (a.center.dy - b.center.dy).abs() < a.height / 2 &&
      b.left >= a.left &&
      b.left - a.right < a.height * 2;

  /// El trozo de un tramo entre dos letras, según lo que ocupa cada una.
  static Rect _parte(Tramo t, int desde, int hasta) {
    if (desde == 0 && hasta == t.texto.length) return t.caja;
    final double todo = _ancho(t.texto);
    if (todo <= 0) return t.caja;
    double x(int n) =>
        t.caja.left + t.caja.width * _ancho(t.texto.substring(0, n)) / todo;
    return Rect.fromLTRB(x(desde), t.caja.top, x(hasta), t.caja.bottom);
  }

  static double _ancho(String texto) {
    if (texto.isEmpty) return 0;
    final TextPainter p = TextPainter(
      // Con un tope al final, los espacios de cola también miden.
      text: TextSpan(text: '$texto|'),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final double w = p.width;
    p.dispose();
    return w;
  }
}
