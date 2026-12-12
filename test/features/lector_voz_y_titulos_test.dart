import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/core/i18n/i18n.dart';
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

  test('la voz conserva el texto después del límite del sintetizador', () {
    final String frase = 'Una frase completa. ' * 500;
    final List<String> bloques = fragmentosDeVoz(frase).toList();
    expect(bloques.length, greaterThan(1));
    expect(bloques.every((String b) => b.length <= 3900), isTrue);
    expect(bloques.join(' '), frase.trim());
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
    }
  });
}
