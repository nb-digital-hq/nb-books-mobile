import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/library/presentation/libro_widgets.dart'
    show porcentajeLegible;
import 'package:nb_books_mobile/features/reader/application/barra_de_paginas.dart';

void main() {
  test('la barra va de la primera página a la última, y vuelve a la misma', () {
    expect(paginaEnBarra(0, 11), 1);
    expect(paginaEnBarra(1, 11), 11);
    for (final int n in <int>[1, 2, 11, 640]) {
      for (int p = 1; p <= n; p++) {
        expect(paginaEnBarra(lugarEnBarra(p, n), n), p, reason: '$p de $n');
      }
    }
    expect(paginaEnBarra(0.5, 0), 1);
  });

  test('saltar cerca de una punta lleva a la punta', () {
    expect(paginaAlSaltar(4, -10, 11), 1);
    expect(paginaAlSaltar(4, 10, 11), 11);
    expect(paginaAlSaltar(20, 10, 200), 30);
    expect(paginaAlSaltar(1, 10, 0), 1);
  });

  test('el porcentaje no dice más de lo leído', () {
    expect(porcentajeLegible(0.329), '32 %');
    expect(porcentajeLegible(0.996), '99 %');
    expect(porcentajeLegible(1), '100 %');
    expect(porcentajeLegible(0.004), '<1 %');
  });
}
