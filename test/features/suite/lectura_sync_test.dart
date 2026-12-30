import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/suite/lectura_sync.dart';

const String obra =
    '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08';

void main() {
  test('el vector compartido con NB Books del PC se codifica igual', () {
    const PosicionLectura m = PosicionLectura(
      obra: obra,
      locator: <String, Object?>{
        'href': 'cap1.xhtml',
        'locations': <String, Object?>{'totalProgression': 0.25},
      },
      progreso: 0.25,
      actualizado: 1766300000,
    );
    final String texto = jsonEncode(m.cuerpo());
    expect(
      texto,
      '{"t":"posicion","obra":"$obra","locator":{"href":"cap1.xhtml","locations":{"totalProgression":0.25}},"progreso":0.25,"actualizado":1766300000}',
    );
    final MensajeLectura? leido = MensajeLectura.desde(
      jsonDecode(texto) as Map<String, Object?>,
    );
    expect(leido, isA<PosicionLectura>());
    expect((leido! as PosicionLectura).progreso, 0.25);
  });

  test('se rechazan obras, progresos y campos fuera del contrato', () {
    Map<String, Object?> p(Map<String, Object?> extra) => <String, Object?>{
      't': 'posicion',
      'obra': obra,
      'locator': <String, Object?>{},
      'progreso': 0.1,
      'actualizado': 1,
      ...extra,
    };
    expect(MensajeLectura.desde(p(<String, Object?>{'obra': 'ABC'})), isNull);
    expect(MensajeLectura.desde(p(<String, Object?>{'progreso': 1.5})), isNull);
    expect(MensajeLectura.desde(p(<String, Object?>{'locator': 3})), isNull);
    expect(MensajeLectura.desde(p(<String, Object?>{'x': 1})), isNull);
    expect(
      MensajeLectura.desde(<String, Object?>{'t': 'solicitud', 'obras': []}),
      isNull,
    );
    expect(
      MensajeLectura.desde(<String, Object?>{
        't': 'solicitud',
        'obras': <String>[obra],
      }),
      isA<SolicitudLectura>(),
    );
  });

  test('un cuerpo de más de 48 KiB no sale', () {
    final PosicionLectura m = PosicionLectura(
      obra: obra,
      locator: <String, Object?>{'text': 'x' * maxCuerpoLectura},
      progreso: 0.5,
      actualizado: 1,
    );
    expect(m.cuerpo(), isNull);
  });

  test(
    'gana la posición más reciente y nunca retrocede con el mismo reloj',
    () {
      expect(ganaRemota(null, (t: 1, p: 0.1)), isTrue);
      expect(ganaRemota((t: 1, p: 0.9), (t: 2, p: 0.1)), isTrue);
      expect(ganaRemota((t: 2, p: 0.1), (t: 1, p: 0.9)), isFalse);
      expect(ganaRemota((t: 2, p: 0.1), (t: 2, p: 0.2)), isTrue);
      expect(ganaRemota((t: 2, p: 0.2), (t: 2, p: 0.1)), isFalse);
    },
  );
}
