import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/core/security/secure_store.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/library/application/estantes.dart';
import 'package:nb_books_mobile/features/profile/perfil.dart';
import 'package:nb_books_mobile/features/study/estudio_screen.dart';
import 'package:nb_books_mobile/features/library/presentation/inicio_screen.dart';
import 'package:nb_books_mobile/features/sync/application/sync_controller.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

class _SyncSinPc extends SyncController {
  @override
  EstadoSync build() => const EstadoSync(
    pc: PairedPc(
      deviceToken: 'prueba',
      fingerprint: null,
      host: '127.0.0.1',
      port: 47830,
      nombre: 'PC de prueba',
    ),
    enlace: Enlace.desconectado,
    error: 'pc_no_encontrado',
  );
}

void main() {
  testWidgets('Inicio indica la desconexión en la barra sin mostrar un aviso', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          librosVisiblesProvider.overrideWithValue(const <Edicion>[]),
          avanceProvider.overrideWithValue(const <String, (double, String)>{}),
          estadisticasProvider.overrideWithValue(
            const Estadisticas(
              libros: 0,
              descargados: 0,
              leyendo: 0,
              terminados: 0,
              anotaciones: 0,
              minutos: 0,
              minutosSemana: 0,
              racha: 0,
              diasSemana: <int>[0, 0, 0, 0, 0, 0, 0],
            ),
          ),
          pendientesProvider.overrideWith(
            (Ref ref) => const Stream<List<Tarjeta>>.empty(),
          ),
          coleccionesProvider.overrideWith(
            (Ref ref) => const Stream<List<Coleccion>>.empty(),
          ),
          nombrePerfilProvider.overrideWith(
            (Ref ref) => const Stream<String>.empty(),
          ),
          syncProvider.overrideWith(_SyncSinPc.new),
        ],
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: const Scaffold(body: InicioScreen()),
        ),
      ),
    );
    expect(find.byTooltip('Sin conexión con el PC'), findsOneWidget);
    expect(find.textContaining('No se encuentra el PC'), findsNothing);
    expect(find.text('Reintentar'), findsNothing);
  });
}
