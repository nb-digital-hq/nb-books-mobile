import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_shell.dart';
import '../../app/tab_reselect.dart';
import '../../features/about/presentation/acerca_screen.dart';
import '../../features/audiobooks/audiolibros_screen.dart';
import '../../features/audiobooks/escucha_screen.dart';
import '../../features/library/presentation/biblioteca_screen.dart';
import '../../features/library/presentation/estante_screen.dart';
import '../../features/library/presentation/ficha_screen.dart';
import '../../features/library/presentation/inicio_screen.dart';
import '../../features/profile/anio_screen.dart';
import '../../features/read_on_pc/mando_screen.dart';
import '../../features/reader/presentation/lector_screen.dart';
import '../../features/search/buscar_screen.dart';
import '../../features/settings/almacenamiento_screen.dart';
import '../../features/settings/configuracion_screen.dart';
import '../../features/settings/copias_screen.dart';
import '../../features/settings/icono_app_screen.dart';
import '../../features/settings/pc_screen.dart';
import '../../features/settings/perfil_screen.dart';
import '../../features/settings/privacidad_screen.dart';
import '../../features/settings/temas_screen.dart';
import '../../features/study/estudio_screen.dart';
import '../../features/study/retos_screen.dart';
import '../../features/study/sesion_screen.dart';
import '../../features/sync/presentation/emparejar_screen.dart';
import '../../features/sync/presentation/seleccion_screen.dart';
import '../../shared/widgets/scroll_persistido.dart';
import '../di/providers.dart';

const String kRutaInicial = 'navegacion.pestana';
const Set<String> _rutasRaiz = <String>{
  '/inicio',
  '/biblioteca',
  '/audiolibros',
  '/buscar',
  '/estudio',
};
// Reanudar una vista no debe volver a abrir el escáner ni enviar órdenes al PC.
final RegExp _vistaRestaurable = RegExp(
  r'^/(?:libro/[^/]+|leer/[^/]+|estante/[^/]+/[^/]+|perfil|anio|configuracion|pc|almacenamiento|temas|icono|copias|privacidad|acerca)$',
);

final rutaInicialProvider = Provider<String?>((Ref ref) => null);

final GlobalKey<NavigatorState> _raiz = GlobalKey<NavigatorState>(
  debugLabel: 'raiz',
);

GoRoute _pestana(String ruta, int i, Widget pantalla) => GoRoute(
  path: ruta,
  builder: (BuildContext context, GoRouterState state) => i == 1
      ? pantalla
      : ScrollPersistido(
          clave: ruta,
          child: ScrollArribaAlReseleccionar(tab: i, child: pantalla),
        ),
);

/// La pantalla que se ve, también si se apiló con `push`.
String rutaActiva(GoRouter router) {
  final RouteMatchList l = router.routerDelegate.currentConfiguration;
  final RouteMatch? hoja = l.lastOrNull;
  return (hoja is ImperativeRouteMatch ? hoja.matches.uri : l.uri).toString();
}

/// Las pestañas viven en un [StatefulShellRoute] con la barra inferior; el
/// lector, la ficha y los ajustes se apilan encima a pantalla completa.
final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final List<String> guardado = (ref.read(rutaInicialProvider) ?? '').split(
    '\n',
  );
  final String inicio = _rutasRaiz.contains(guardado.first)
      ? guardado.first
      : '/inicio';
  final String? vista =
      guardado.length == 2 && _vistaRestaurable.hasMatch(guardado.last)
      ? guardado.last
      : null;
  final GoRouter router = GoRouter(
    navigatorKey: _raiz,
    initialLocation: inicio,
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        parentNavigatorKey: _raiz,
        builder:
            (
              BuildContext context,
              GoRouterState state,
              StatefulNavigationShell shell,
            ) => AppShell(navigationShell: shell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[_pestana('/inicio', 0, const InicioScreen())],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              _pestana('/biblioteca', 1, const BibliotecaScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              _pestana('/audiolibros', 2, const AudiolibrosScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[_pestana('/buscar', 3, const BuscarScreen())],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[_pestana('/estudio', 4, const EstudioScreen())],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/libro/:id',
        builder: (BuildContext context, GoRouterState state) =>
            FichaScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/escucha',
        builder: (BuildContext context, GoRouterState state) =>
            const EscuchaScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/leer/:id',
        builder: (BuildContext context, GoRouterState state) => LectorScreen(
          edicionId: state.pathParameters['id']!,
          destino: state.extra as Map<String, dynamic>?,
        ),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/emparejar',
        builder: (BuildContext context, GoRouterState state) =>
            const EmparejarScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/seleccion',
        builder: (BuildContext context, GoRouterState state) =>
            const SeleccionScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/mando',
        builder: (BuildContext context, GoRouterState state) =>
            switch (state.extra) {
              final String id => MandoScreen(abrir: id),
              // Seguir en el PC desde el lector: el libro y la frase.
              final (String, Map<String, dynamic>) x => MandoScreen(
                abrir: x.$1,
                en: x.$2,
              ),
              _ => const MandoScreen(),
            },
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/perfil',
        builder: (BuildContext context, GoRouterState state) =>
            const PerfilScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/anio',
        builder: (BuildContext context, GoRouterState state) =>
            const AnioScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/repaso',
        builder: (BuildContext context, GoRouterState state) =>
            const SesionScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/retos',
        builder: (BuildContext context, GoRouterState state) =>
            const RetosScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/pc',
        builder: (BuildContext context, GoRouterState state) =>
            const PcScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/almacenamiento',
        builder: (BuildContext context, GoRouterState state) =>
            const AlmacenamientoScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/configuracion',
        builder: (BuildContext context, GoRouterState state) =>
            const ConfiguracionScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/temas',
        builder: (BuildContext context, GoRouterState state) =>
            const TemasScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/icono',
        builder: (BuildContext context, GoRouterState state) =>
            const IconoAppScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/copias',
        builder: (BuildContext context, GoRouterState state) =>
            const CopiasScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/privacidad',
        builder: (BuildContext context, GoRouterState state) =>
            const PrivacidadScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/estante/:tipo/:valor',
        builder: (BuildContext context, GoRouterState state) => EstanteScreen(
          tipo: state.pathParameters['tipo']!,
          valor: state.pathParameters['valor']!,
        ),
      ),
      GoRoute(
        parentNavigatorKey: _raiz,
        path: '/acerca',
        builder: (BuildContext context, GoRouterState state) =>
            const AcercaScreen(),
      ),
    ],
  );
  String raiz = inicio;
  String? ultima;
  bool restaurando = vista != null;
  void guardarRuta() {
    if (restaurando) return;
    final RouteMatchList configuracion =
        router.routerDelegate.currentConfiguration;
    final String rutaBase = configuracion.uri.path;
    if (_rutasRaiz.contains(rutaBase)) raiz = rutaBase;
    final String activa = rutaActiva(router);
    final String valor = _vistaRestaurable.hasMatch(activa)
        ? '$raiz\n$activa'
        : raiz;
    if (valor == ultima) return;
    ultima = valor;
    unawaited(ref.read(databaseProvider).fijarAjuste(kRutaInicial, valor));
  }

  router.routerDelegate.addListener(guardarRuta);
  if (vista != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!ref.mounted) return;
      restaurando = false;
      if (router.routerDelegate.currentConfiguration.uri.path == inicio) {
        unawaited(router.push<void>(vista));
      } else {
        guardarRuta();
      }
    });
  }
  ref.onDispose(() {
    router.routerDelegate.removeListener(guardarRuta);
    router.dispose();
  });
  return router;
});
