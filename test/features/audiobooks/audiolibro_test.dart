import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/audiobooks/audiolibro.dart';

void main() {
  const List<Capitulo> caps = <Capitulo>[
    Capitulo('I', 0, 60000),
    Capitulo('II', 60000, 120000),
    Capitulo('III', 121000, 200000),
  ];

  test('encuentra lo que suena, y nada en los silencios', () {
    expect(tramoEn(caps, 0), 0);
    expect(tramoEn(caps, 59999), 0);
    expect(tramoEn(caps, 60000), 1);
    expect(tramoEn(caps, 120500), -1);
    expect(tramoEn(caps, 200000), -1);
    expect(tramoEn(const <Capitulo>[], 5), -1);
  });

  test('volver va primero al principio del capítulo que suena', () {
    expect(destinoDeCapitulo(caps, 70000, -1), 60000);
    expect(destinoDeCapitulo(caps, 62000, -1), 0);
    expect(destinoDeCapitulo(caps, 1000, -1), 0);
    expect(destinoDeCapitulo(caps, 70000, 1), 121000);
    expect(destinoDeCapitulo(caps, 130000, 1), isNull);
    expect(destinoDeCapitulo(const <Capitulo>[], 0, 1), isNull);
  });

  test('el reloj cuenta horas solo si las hay', () {
    expect(reloj(129000), '2:09');
    expect(reloj(3729000), '1:02:09');
    expect(reloj(-5), '0:00');
  });

  test('quita el pie de ilustración pegado a un capítulo', () {
    expect(tituloDeCapitulo('“He came down to see” CHAPTER II.'), 'CHAPTER II');
    expect(tituloDeCapitulo('Capítulo 3:  La carta'), 'Capítulo 3: La carta');
  });

  test('la voz se apaga despacio', () {
    expect(volumenAlDormir(60000), 1);
    expect(volumenAlDormir(6000), 0.5);
    expect(volumenAlDormir(-1), 0);
  });

  test('lee lo que manda el PC y se salta lo que no entiende', () {
    final DetalleDeAudiolibro d = DetalleDeAudiolibro.de(
      jsonEncode(<String, dynamic>{
        'capitulos': <dynamic>[
          <String, dynamic>{'titulo': 'I', 'desde_ms': 0, 'hasta_ms': 9},
          'roto',
        ],
        'frases': <dynamic>[
          <dynamic>[0, 5, 'Una.', true],
          <dynamic>[5, 9, 'Dos.', false, 42],
          <dynamic>[9, 12, 'Tres.', true],
          <dynamic>[1],
        ],
        'marcas': <dynamic>[
          <String, dynamic>{
            'desde_ms': 0,
            'locator': <String, dynamic>{'href': 'a'},
          },
          <String, dynamic>{
            'desde_ms': 9,
            'locator': <String, dynamic>{'href': 'b'},
          },
        ],
      }),
    );
    expect(d.capitulos, hasLength(1));
    expect(d.parrafos.map((p) => (p.primera, p.frases.length)), <(int, int)>[
      (0, 2),
      (2, 1),
    ]);
    expect(d.locatorEn(8)!['href'], 'a');
    expect(d.locatorEn(8)!['locations'], <String, dynamic>{
      'fragments': <String>['#char=42'],
    });
    expect(d.locatorEn(8)!['text'], <String, dynamic>{'highlight': 'Dos.'});
    expect(d.locatorEn(2)!.containsKey('text'), isFalse);
    expect(d.locatorEn(99)!['href'], 'b');
    expect(const DetalleDeAudiolibro().locatorEn(0), isNull);
  });
}
