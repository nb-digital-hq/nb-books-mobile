import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/reader/application/titulo_del_capitulo.dart';

void main() {
  const List<String> orden = <String>['portada', 'todo', 'sigue', 'fin'];
  const Map<String, List<(double, String)>> capitulos =
      <String, List<(double, String)>>{
        'todo': <(double, String)>[(0, 'Uno'), (0.4, 'Dos'), (0.9, 'Tres')],
        'fin': <(double, String)>[(0, 'Final')],
      };
  String? en(int i, double dentro) =>
      tituloDelCapitulo(capitulos, orden, i, dentro);

  test('varios capítulos en un archivo se distinguen por dónde empiezan', () {
    expect(en(1, 0), 'Uno');
    expect(en(1, 0.39), 'Uno');
    expect(en(1, 0.4), 'Dos');
    expect(en(1, 1), 'Tres');
  });

  test('lo que el índice no nombra continúa el capítulo de antes', () {
    expect(en(2, 0), 'Tres');
    expect(en(3, 0), 'Final');
    expect(en(0, 0.5), isNull);
    expect(tituloDelCapitulo(capitulos, const <String>[], 0, 0), isNull);
  });
}
