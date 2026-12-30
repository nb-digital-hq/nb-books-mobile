import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/shared/theme/nb_estilo.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';
import 'package:nb_books_mobile/shared/widgets/bottom_nav.dart';
import 'package:nb_books_mobile/shared/widgets/chip_pill.dart';

void main() {
  test(
    'se guarda con la misma clave que en el PC y lo desconocido es Tonal',
    () {
      expect(NbLenguaje.values.map((NbLenguaje l) => l.id), <String>[
        'material',
        'cupertino',
        'fluent',
      ]);
      expect(NbLenguaje.desde('fluent'), NbLenguaje.nitido);
      expect(NbLenguaje.desde('otro'), NbLenguaje.tonal);
      expect(NbLenguaje.desde(null), NbLenguaje.tonal);
    },
  );

  test('cambia las formas y nunca los colores', () {
    final String tema = kNbThemes.first.key;
    final List<ThemeData> t = <ThemeData>[
      for (final NbLenguaje l in NbLenguaje.values) NbTheme.build(tema, l),
    ];
    expect(t.map((ThemeData x) => x.colorScheme).toSet(), hasLength(1));
    expect(
      t.map((ThemeData x) => x.extension<NbEstilo>()!.radioTarjeta).toSet(),
      hasLength(3),
    );
  });

  for (final NbLenguaje l in NbLenguaje.values) {
    testWidgets(
      'la barra y las fichas caben en un teléfono pequeño: ${l.name}',
      (WidgetTester tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 568);
        addTearDown(tester.view.reset);
        int pulsado = -1;
        await tester.pumpWidget(
          MaterialApp(
            theme: NbTheme.build(kNbThemes.first.key, l),
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: Scaffold(
                body: Wrap(
                  children: <Widget>[
                    ChipPill(label: 'Todos', active: true, onTap: () {}),
                    ChipPill(label: 'Leyendo', onTap: () {}),
                  ],
                ),
                bottomNavigationBar: BottomNav(
                  currentIndex: 0,
                  onTap: (int i) => pulsado = i,
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Estudio'));
        expect(pulsado, 4);
      },
    );
  }
}
