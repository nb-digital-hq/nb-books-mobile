import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/local_books/libros_del_telefono.dart';

void main() {
  test('el nombre de un archivo se enseña como un título', () {
    expect(tituloDelArchivo('cuaderno-de-ruta.pdf'), 'Cuaderno de ruta');
    expect(
      tituloDelArchivo('manual_de_usuario.v2.pdf'),
      'Manual de usuario.v2',
    );
    // Con espacios, el guion es suyo.
    expect(
      tituloDelArchivo('El hombre-lobo de París.epub'),
      'El hombre-lobo de París',
    );
    expect(tituloDelArchivo('.epub'), '.epub');
  });
}
