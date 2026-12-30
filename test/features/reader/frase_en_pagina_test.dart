import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/reader/application/frase_en_pagina.dart';

Tramo _renglon(String texto, double y) =>
    (texto: texto, caja: Rect.fromLTWH(0.1, y, 0.8, 0.02));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('marca la frase renglón a renglón y solo lo que dice', () {
    final FraseEnPagina p = FraseEnPagina(<Tramo>[
      _renglon('El faro se apagó. La niña su-', 0.10),
      _renglon('bió la escalera. Nadie más.', 0.13),
    ]);
    final List<Rect> r = p.marcar('La niña subió la escalera.');
    expect(r, hasLength(2));
    expect(r.first.left, greaterThan(0.5));
    // El guion de corte no se dice, así que no se marca.
    expect(r.first.right, inInclusiveRange(0.86, 0.9));
    expect(r.last.left, closeTo(0.1, 0.02));
    expect(r.last.right, inInclusiveRange(0.5, 0.65));
  });

  test('una frase repetida se marca donde va la voz', () {
    final FraseEnPagina p = FraseEnPagina(<Tramo>[
      _renglon('—Sí, claro.', 0.10),
      _renglon('—No lo creo.', 0.13),
      _renglon('—Sí, claro.', 0.16),
    ]);
    expect(p.marcar('—Sí, claro.').single.top, closeTo(0.10, 1e-9));
    expect(p.marcar('—No lo creo.').single.top, closeTo(0.13, 1e-9));
    expect(p.marcar('—Sí, claro.').single.top, closeTo(0.16, 1e-9));
  });

  test('lo que no está en la página no marca nada', () {
    final FraseEnPagina p = FraseEnPagina(<Tramo>[_renglon('Hola.', 0.1)]);
    expect(p.marcar('Adiós.'), isEmpty);
    expect(p.marcar('  '), isEmpty);
    expect(FraseEnPagina(const <Tramo>[]).marcar('Hola.'), isEmpty);
  });

  test('los renglones van seguidos y el pie de lámina, aparte', () {
    expect(
      textoCorrido(<Tramo>[
        _renglon('Vista del puerto, lámina 2', 0.10),
        _renglon('Aquella tarde la niña vio a', 0.16),
        _renglon('Marta en la escalera del', 0.19),
        _renglon('faro, con una lám-', 0.22),
        // Al otro lado de una imagen, la misma frase.
        _renglon('para y nadie más.', 0.60),
      ]),
      'Vista del puerto, lámina 2\n'
      'Aquella tarde la niña vio a Marta en la escalera del faro, con una '
      'lámpara y nadie más.',
    );
  });
}
