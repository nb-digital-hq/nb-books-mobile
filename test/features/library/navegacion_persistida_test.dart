import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:nb_books_mobile/core/di/providers.dart';
import 'package:nb_books_mobile/core/router/app_router.dart';
import 'package:nb_books_mobile/core/security/secure_store.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/library/presentation/biblioteca_screen.dart';
import 'package:nb_books_mobile/features/sync/application/sync_controller.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';
import 'package:nb_books_mobile/shared/widgets/scroll_persistido.dart';

import '../../support/pc_falso.dart';

class _ConexionControlada extends SyncController {
  @override
  EstadoSync build() => const EstadoSync();

  void cambiarPc(PairedPc? pc) => state = EstadoSync(pc: pc);
}

class _Preferencias extends AppDatabase {
  _Preferencias() : super(NativeDatabase.memory());

  final Map<String, String> valores = <String, String>{};

  @override
  Future<String?> ajuste(String clave) async => valores[clave];

  @override
  Future<void> fijarAjuste(String clave, String valor) async {
    valores[clave] = valor;
  }

  @override
  Stream<String?> vigilarAjuste(String clave) =>
      Stream<String?>.value(valores[clave]);

  @override
  Stream<List<Edicion>> vigilarEdiciones() =>
      Stream<List<Edicion>>.value(<Edicion>[]);

  @override
  Stream<List<Coleccion>> vigilarColecciones() =>
      Stream<List<Coleccion>>.value(<Coleccion>[]);

  @override
  Stream<List<Posicion>> vigilarPosiciones() =>
      Stream<List<Posicion>>.value(<Posicion>[]);
  @override
  Stream<List<Sesion>> vigilarSesiones() =>
      Stream<List<Sesion>>.value(<Sesion>[]);

  @override
  Stream<List<Anotacion>> vigilarTodasLasAnotaciones() =>
      Stream<List<Anotacion>>.value(<Anotacion>[]);
}

void main() {
  testWidgets(
    'restaura el perfil sobre la pestaña guardada y registra el regreso',
    (WidgetTester tester) async {
      final _Preferencias db = _Preferencias();
      late GoRouter router;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncProvider.overrideWith(_ConexionControlada.new),
            rutaInicialProvider.overrideWithValue('/biblioteca\n/perfil'),
          ],
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? child) {
              router = ref.watch(appRouterProvider);
              return MaterialApp.router(
                theme: NbTheme.build(kNbThemes.first.key),
                routerConfig: router,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.last.matchedLocation,
        '/perfil',
      );
      expect(db.valores[kRutaInicial], '/biblioteca\n/perfil');
      router.pop();
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.last.matchedLocation,
        '/biblioteca',
      );
      expect(db.valores[kRutaInicial], '/biblioteca');
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(db.close);
    },
  );

  testWidgets('Biblioteca conserva la subpestaña al emparejar y desvincular', (
    WidgetTester tester,
  ) async {
    final _Preferencias db = _Preferencias();
    final _ConexionControlada sync = _ConexionControlada();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncProvider.overrideWith(() => sync),
          subpestanaBibliotecaProvider.overrideWithValue(2),
        ],
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: const Scaffold(body: BibliotecaScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    int activa() =>
        tester.widget<TabBar>(find.byType(TabBar)).controller?.index ??
        DefaultTabController.of(tester.element(find.byType(TabBar))).index;
    expect(activa(), 2);
    sync.cambiarPc(PcFalso.pc);
    await tester.pumpAndSettle();
    expect(activa(), 2);
    sync.cambiarPc(null);
    await tester.pumpAndSettle();
    expect(activa(), 2);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });

  testWidgets('descargar todo está en el menú, y solo con el PC', (
    WidgetTester tester,
  ) async {
    final _Preferencias db = _Preferencias();
    final _ConexionControlada sync = _ConexionControlada();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncProvider.overrideWith(() => sync),
        ],
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: const Scaffold(body: BibliotecaScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final Finder menu = find.byType(PopupMenuButton<String>);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('Descargar todo'), findsNothing);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    sync.cambiarPc(PcFalso.pc);
    await tester.pumpAndSettle();
    expect(find.text('Descargar todo'), findsNothing);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    // Sin nada por descargar se ve, pero no se puede elegir.
    final Finder opcion = find.ancestor(
      of: find.text('Descargar todo'),
      matching: find.byType(PopupMenuItem<String>),
    );
    expect(tester.widget<PopupMenuItem<String>>(opcion).enabled, isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });

  testWidgets(
    'la lista restaura el desplazamiento guardado al montarse otra vez',
    (WidgetTester tester) async {
      final _Preferencias db = _Preferencias();
      db.valores['scroll.prueba'] = '500';
      Widget vista() => ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: Scaffold(
            body: ScrollPersistido(
              clave: 'prueba',
              child: ListView.builder(
                itemExtent: 50,
                itemCount: 80,
                itemBuilder: (_, int i) => Text('$i'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(vista());
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        500,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(db.close);
    },
  );
}
