import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/library/application/biblioteca.dart';

Posicion en(String dispositivo, double? progresion, [String locator = '{}']) =>
    Posicion(
      edicion: 'a',
      dispositivo: dispositivo,
      locator: locator,
      progresion: progresion,
      actualizadoEn: '2026-12-28T10:00:00.000Z',
      pendiente: false,
    );

void main() {
  test('se ofrece saltar cuando el PC va más adelante', () {
    expect(vaMasAdelante(en('pc', 0.04), en('telefono', 0.001)), isTrue);
    expect(vaMasAdelante(en('pc', 0.04), null), isTrue);
  });

  test('no se ofrece volver atrás ni saltar un párrafo', () {
    expect(vaMasAdelante(en('pc', 0.04), en('telefono', 0.5)), isFalse);
    expect(vaMasAdelante(en('pc', 0.502), en('telefono', 0.5)), isFalse);
    expect(vaMasAdelante(en('pc', 0), null), isFalse);
  });

  test('sin progresión apuntada vale la del Locator', () {
    const String l = '{"locations":{"totalProgression":0.3}}';
    expect(progresionDePosicion(en('pc', null, l)), 0.3);
    expect(vaMasAdelante(en('pc', null, l), en('telefono', 0.1)), isTrue);
  });
}
