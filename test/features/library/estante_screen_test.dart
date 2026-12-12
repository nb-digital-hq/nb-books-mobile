import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/library/application/estantes.dart';
import 'package:nb_books_mobile/features/library/application/fotos_de_autores.dart';
import 'package:nb_books_mobile/features/library/presentation/estante_screen.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

void main() {
  testWidgets('La estantería recibe el nombre decodificado de la ruta', (
    WidgetTester tester,
  ) async {
    const String autor = 'Irene Solís 100%';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          librosVisiblesProvider.overrideWithValue(const <Edicion>[]),
          avanceProvider.overrideWithValue(const <String, (double, String)>{}),
          coleccionesProvider.overrideWith(
            (Ref ref) => const Stream<List<Coleccion>>.empty(),
          ),
          fotoDeAutorProvider.overrideWith((Ref ref, String nombre) => null),
        ],
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: const EstanteScreen(tipo: 'autor', valor: autor),
        ),
      ),
    );
    expect(find.text(autor), findsOneWidget);
  });
}
