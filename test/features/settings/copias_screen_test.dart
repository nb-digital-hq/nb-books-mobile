import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/core/di/providers.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/settings/copias_screen.dart';
import 'package:nb_books_mobile/features/suite/copias_suite.dart';
import 'package:nb_books_mobile/shared/theme/nb_estilo.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

void main() {
  for (final NbLenguaje l in NbLenguaje.values) {
    testWidgets('cabe, pregunta antes y dice que no faltaba nada: ${l.name}', (
      WidgetTester tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.reset);
      final Directory docs = Directory.systemTemp.createTempSync('nbb-pant');
      addTearDown(() => docs.deleteSync(recursive: true));
      final AppDatabase db = AppDatabase(NativeDatabase.memory());
      await tester.runAsync(
        () => hacerCopia(db, Directory('${docs.path}/copias')),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            documentosProvider.overrideWithValue(docs),
          ],
          child: MaterialApp(
            theme: NbTheme.build(kNbThemes.first.key, l),
            builder: (BuildContext context, Widget? h) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.5)),
              child: h!,
            ),
            home: const CopiasScreen(),
          ),
        ),
      );
      final Finder copia = find.text('Toca para recuperar lo que falte');
      await tester.scrollUntilVisible(copia, 120);
      await tester.ensureVisible(copia);
      await tester.pumpAndSettle();
      await tester.tap(copia);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        await tester.tap(find.text('Recuperar'));
        for (int i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      expect(find.text('No faltaba nada: ya lo tienes todo.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 3));
      await tester.runAsync(db.close);
    });
  }
}
