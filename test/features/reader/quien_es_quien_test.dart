import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/reader/application/quien_es_quien.dart';

Map<String, dynamic> _nombre(String n) => <String, dynamic>{
  'name': n,
  'mentions': 3,
  'strip': <int>[1, 0, 2],
  'first': <String, dynamic>{'href': 'c'},
  'merged': <String>[],
};

void main() {
  test('la compañía va de quien más sale con él a quien menos', () {
    final MundoDelLibro m = MundoDelLibro.de(<String, dynamic>{
      'names': <dynamic>[_nombre('Pip'), _nombre('Joe'), _nombre('Estella')],
      'links': <dynamic>[
        <String, dynamic>{'a': 0, 'b': 1, 'together': 2},
        <String, dynamic>{'a': 0, 'b': 2, 'together': 9},
      ],
      'until': 0.4,
      'hidden': <dynamic>['Londres'],
    });
    expect(m.companiaDe(0).map((x) => x.indice), <int>[2, 1]);
    expect(m.companiaDe(1).single.juntos, 2);
    expect(m.filasConLineas, 3);
    expect(m.quitados, <String>['Londres']);
  });

  String marcado(String texto, List<String> nombres) => senalar(
    texto,
    nombres,
  ).map((t) => t.nombre ? '[${t.texto}]' : t.texto).join();

  test('los nombres se señalan sin mirar tildes y sin partir palabras', () {
    expect(
      marcado('José y Josefa vieron a JOSE.', <String>['Jose']),
      '[José] y Josefa vieron a [JOSE].',
    );
    expect(
      marcado('Miss Havisham y Havisham.', <String>[
        'Havisham',
        'Miss Havisham',
      ]),
      '[Miss Havisham] y [Havisham].',
    );
    expect(marcado('Nadie.', <String>['', ' ']), 'Nadie.');
    // Un nombre con signos no se toma por una expresión.
    expect(
      marcado('El Sr. (B) salió.', <String>['(B)']),
      'El Sr. [(B)] salió.',
    );
  });
}
