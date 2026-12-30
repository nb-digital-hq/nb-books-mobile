import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../study/practica.dart' show quitarTildes;

/// Un nombre del libro, como lo cuenta el motor.
@immutable
class NombreDelLibro {
  const NombreDelLibro({
    required this.nombre,
    required this.menciones,
    required this.franja,
    required this.primera,
    required this.unidos,
  });

  final String nombre;
  final int menciones;

  /// Cuántas veces sale en cada tramo del libro.
  final List<int> franja;

  /// El Locator de donde sale por primera vez.
  final Map<String, dynamic> primera;

  /// Los nombres que la persona ha unido a este.
  final List<String> unidos;
}

typedef Cruce = ({int a, int b, int juntos});

@immutable
class MundoDelLibro {
  const MundoDelLibro({
    required this.nombres,
    required this.cruces,
    required this.hasta,
    required this.quitados,
  });

  factory MundoDelLibro.de(Map<String, dynamic> m) => MundoDelLibro(
    nombres: <NombreDelLibro>[
      for (final Map<String, dynamic> n
          in (m['names'] as List<dynamic>).cast<Map<String, dynamic>>())
        NombreDelLibro(
          nombre: n['name'] as String,
          menciones: (n['mentions'] as num).toInt(),
          franja: <int>[
            for (final Object? v in n['strip'] as List<dynamic>)
              (v! as num).toInt(),
          ],
          primera: n['first'] as Map<String, dynamic>,
          unidos: (n['merged'] as List<dynamic>).cast<String>(),
        ),
    ],
    cruces: <Cruce>[
      for (final Map<String, dynamic> l
          in (m['links'] as List<dynamic>).cast<Map<String, dynamic>>())
        (
          a: (l['a'] as num).toInt(),
          b: (l['b'] as num).toInt(),
          juntos: (l['together'] as num).toInt(),
        ),
    ],
    hasta: (m['until'] as num).toDouble(),
    quitados: (m['hidden'] as List<dynamic>).cast<String>(),
  );

  final List<NombreDelLibro> nombres;
  final List<Cruce> cruces;

  /// Hasta dónde se ha mirado, de 0 a 1.
  final double hasta;
  final List<String> quitados;

  /// Con quién sale el nombre de esa posición, de los que más a los que menos.
  List<({int indice, int juntos})> companiaDe(int indice) {
    final List<({int indice, int juntos})> l = <({int indice, int juntos})>[
      for (final Cruce x in cruces)
        if (x.a == indice || x.b == indice)
          (indice: x.a == indice ? x.b : x.a, juntos: x.juntos),
    ];
    l.sort(
      (({int indice, int juntos}) x, ({int indice, int juntos}) y) =>
          y.juntos != x.juntos ? y.juntos - x.juntos : x.indice - y.indice,
    );
    return l;
  }

  /// Hasta qué fila llegan las líneas.
  int get filasConLineas => cruces.fold<int>(
    0,
    (int n, Cruce x) => math.max(n, math.max(x.a, x.b) + 1),
  );
}

/// Parte un pasaje por donde salen los nombres, sin distinguir tildes ni
/// mayúsculas.
List<({String texto, bool nombre})> senalar(
  String texto,
  Iterable<String> nombres,
) {
  final String plano = quitarTildes(texto);
  final List<String> buscados = <String>[
    for (final String n in nombres)
      if (n.trim().isNotEmpty) quitarTildes(n.trim()),
  ]..sort((String a, String b) => b.length - a.length);
  // Con otra longitud, las posiciones de lo buscado no serían las de lo escrito.
  if (buscados.isEmpty || plano.length != texto.length) {
    return <({String texto, bool nombre})>[(texto: texto, nombre: false)];
  }
  final RegExp buscado = RegExp(
    '(?<![\\p{L}\\p{N}])(?:${buscados.map(RegExp.escape).join('|')})'
    '(?![\\p{L}\\p{N}])',
    unicode: true,
  );
  final List<({String texto, bool nombre})> trozos =
      <({String texto, bool nombre})>[];
  int suelto = 0;
  for (final RegExpMatch m in buscado.allMatches(plano)) {
    if (m.start > suelto) {
      trozos.add((texto: texto.substring(suelto, m.start), nombre: false));
    }
    trozos.add((texto: texto.substring(m.start, m.end), nombre: true));
    suelto = m.end;
  }
  if (suelto < texto.length) {
    trozos.add((texto: texto.substring(suelto), nombre: false));
  }
  return trozos;
}
