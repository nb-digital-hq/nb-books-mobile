import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/core/i18n/i18n.dart';
import 'package:nb_books_mobile/features/reader/application/frases_de_voz.dart';
import 'package:nb_books_mobile/features/reader/application/guardado_de_posicion.dart';
import 'package:nb_books_mobile/features/reader/presentation/lector_screen.dart';

void main() {
  test(
    'cerrar el lector vacía la última posición sin esperar el debounce',
    () async {
      final GuardadoDePosicion guardado = GuardadoDePosicion();
      final List<int> escrituras = <int>[];
      guardado.programar(() async => escrituras.add(1));
      guardado.programar(() async => escrituras.add(2));
      expect(escrituras, isEmpty);
      await guardado.vaciar();
      expect(escrituras, <int>[2]);
      await guardado.vaciar();
      expect(escrituras, <int>[2]);
    },
  );

  test('la voz lee frase a frase y no pierde texto', () {
    final String texto = 'Una frase completa y con cuerpo suficiente. ' * 500;
    final List<String> frases = frasesDeVoz(texto).toList();
    expect(frases, hasLength(500));
    expect(frases.join(' '), texto.trim());
    // Sin un solo punto también se parte, y tampoco entre las mitades de un carácter.
    for (final String seguido in <String>[
      'palabra ' * 400,
      '\u{1F4DA}' * 700,
    ]) {
      final List<String> trozos = frasesDeVoz(seguido).toList();
      expect(trozos.every((String t) => t.length <= 300), isTrue);
      expect(trozos.join().replaceAll(' ', ''), seguido.replaceAll(' ', ''));
      expect(trozos.every((String t) => !t.endsWith('\uD83D')), isTrue);
    }
  });

  test('una frase acaba donde acaba, y no en una abreviatura', () {
    expect(
      frasesDeVoz(
        'Capítulo 1\n—¿Quién vive ahí? —preguntó el Sr. Ruiz a todos los '
        'presentes. «Nadie que tú conozcas, muchacho», dijo J. R. Tolkien. Sí.',
      ).toList(),
      <String>[
        'Capítulo 1',
        '—¿Quién vive ahí? —preguntó el Sr. Ruiz a todos los presentes.',
        '«Nadie que tú conozcas, muchacho», dijo J. R. Tolkien.',
        'Sí.',
      ],
    );
    // Las líneas de un PDF parten las frases por cualquier sitio.
    expect(
      frasesDeVoz('La niebla bajaba del\nmonte y se tendía\nsobre todo.'),
      <String>['La niebla bajaba del monte y se tendía sobre todo.'],
    );
    expect(frasesDeVoz(' \n \n'), isEmpty);
  });

  test('los títulos de respaldo respetan los tres idiomas', () {
    addTearDown(() => fijarIdioma(Idioma.es));
    for (final (Idioma i, String p, String s) in <(Idioma, String, String)>[
      (Idioma.es, 'Página 3', 'Sección 7'),
      (Idioma.en, 'Page 3', 'Section 7'),
      (Idioma.pt, 'Página 3', 'Seção 7'),
    ]) {
      fijarIdioma(i);
      expect(tituloDelMotor('Página 3'), p);
      expect(tituloDelMotor('Sección 7'), s);
      expect(tituloDelMotor('Prólogo'), 'Prólogo');
      expect(tituloDelMotor('Al fuego. CAPÍTULO XI.'), 'CAPÍTULO XI');
    }
  });
}
