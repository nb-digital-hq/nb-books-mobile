import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/local_books/libros_del_telefono.dart';

void main() {
  String? aviso(int entraron, int yaEstaban, {bool ocultos = false}) =>
      avisoDeAnadidos((
        entraron: entraron,
        yaEstaban: yaEstaban,
      ), ocultos: ocultos);

  test('dice qué pasó al añadir, también si no entró nada', () {
    expect(aviso(1, 0), '1 libro añadido.');
    expect(aviso(3, 1), '3 libros añadidos.');
    expect(aviso(0, 1), 'Ese libro ya lo tenías.');
    expect(aviso(0, 2), 'Esos libros ya los tenías.');
    expect(aviso(0, 0), isNull);
  });

  test('avisa si lo añadido no se va a ver', () {
    expect(
      aviso(1, 0, ocultos: true),
      '1 libro añadido. Los libros del teléfono están ocultos.',
    );
  });
}
