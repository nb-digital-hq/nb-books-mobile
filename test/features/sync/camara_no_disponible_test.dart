import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/core/i18n/i18n.dart';
import 'package:nb_books_mobile/features/sync/presentation/emparejar_screen.dart';

void main() {
  tearDown(() => fijarIdioma(Idioma.es));

  for (final Idioma idioma in <Idioma>[Idioma.es, Idioma.en, Idioma.pt]) {
    testWidgets(
      'cámara negada: motivo, Ajustes y alternativa (${idioma.name})',
      (WidgetTester tester) async {
        fijarIdioma(idioma);
        int ajustes = 0;
        int escribir = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CamaraNoDisponible(
                onAbrirAjustes: () => ajustes++,
                onEscribir: () => escribir++,
              ),
            ),
          ),
        );
        expect(find.textContaining('NB Books'), findsOneWidget);
        await tester.tap(find.byType(FilledButton));
        await tester.tap(find.byType(TextButton));
        expect(ajustes, 1);
        expect(escribir, 1);
      },
    );
  }
}
