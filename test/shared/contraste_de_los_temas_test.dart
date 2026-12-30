import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

double _contraste(Color a, Color b) {
  final double x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

/// Lo que se lee tiene que leerse en todos los temas, no solo en el que se prueba.
void main() {
  test('los botones y el texto se leen en todos los temas', () {
    final List<String> mal = <String>[
      for (final NbThemeDef t in kNbThemes) ...<String>[
        if (_contraste(t.colors.ink, t.colors.accent) < 4.5)
          '${t.key}: sobre el acento ${_contraste(t.colors.ink, t.colors.accent).toStringAsFixed(1)}',
        if (_contraste(
              NbTheme.build(t.key).snackBarTheme.actionTextColor!,
              NbTheme.build(t.key).snackBarTheme.backgroundColor!,
            ) <
            4.5)
          '${t.key}: el botón de un aviso no se lee',
        for (final (String n, Color c, double pide)
            in <(String, Color, double)>[
              ('texto', t.colors.text, 7),
              ('secundario', t.colors.text2, 4.5),
              ('apagado', t.colors.text3, 3),
              ('acento', t.colors.accent, 3),
            ])
          for (final Color f in <Color>[t.colors.bg, t.colors.bg2])
            if (_contraste(c, f) < pide)
              '${t.key}: $n ${_contraste(c, f).toStringAsFixed(1)}',
      ],
    ];
    expect(mal, isEmpty, reason: mal.join('\n'));
  });
}
