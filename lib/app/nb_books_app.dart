import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/di/providers.dart';
import '../core/i18n/i18n.dart';
import '../core/i18n/idioma_controller.dart';
import '../core/router/app_router.dart';
import '../data/db/database.dart';
import '../features/audiobooks/escucha.dart';
import '../features/profile/perfil.dart';
import '../features/suite/copias_suite.dart';
import '../features/suite/lectura_del_dia.dart';
import '../features/suite/suite_hub.dart';
import '../features/sync/application/sync_controller.dart';
import '../features/widgets/widgets_inicio.dart';
import '../shared/theme/nb_estilo.dart';
import '../shared/theme/nb_theme.dart';
import '../shared/theme/theme_controller.dart';

/// El widget raíz: tema, idioma y router. Al volver a primer plano sincroniza,
/// que es cuando más probable es que el PC tenga algo nuevo.
class NbBooksApp extends ConsumerStatefulWidget {
  const NbBooksApp({super.key});

  @override
  ConsumerState<NbBooksApp> createState() => _NbBooksAppState();
}

class _NbBooksAppState extends ConsumerState<NbBooksApp> {
  AppLifecycleListener? _ciclo;

  /// Arrancada sin pantalla (desde el widget), lo pedido en `main` se perdió: se repite la
  /// primera vez que se ve. Solo esa, que el lector pone luego su pantalla completa.
  bool _bordesPorPedir =
      WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onResume: () {
        if (_bordesPorPedir) {
          _bordesPorPedir = false;
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge).ignore();
        }
        ref.read(syncProvider.notifier).sincronizar();
        _rutaDeFuera();
      },
    );
    // Hábito «Leer» de NB SelfCare Mobile: se reescribe cuando cambian los minutos
    // de hoy o la racha, no con cada libro o anotación.
    ref.listenManual<(int, int)>(
      estadisticasProvider.select(
        (Estadisticas e) =>
            (e.diasSemana.isEmpty ? 0 : e.diasSemana.last, e.racha),
      ),
      (_, _) => publicarLectura(ref.read(estadisticasProvider)).ignore(),
      fireImmediately: true,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _rutaDeFuera();
      // Escuchado y no solo leído: sin nadie que lo escuche, Riverpod pausa sus avisos.
      ref
          .listenManual<WidgetsDeInicio>(widgetsDeInicioProvider, (_, _) {})
          .read()
          .iniciar()
          .ignore();
      // Copia automática diaria para el relevo de copias de NB Hub Mobile.
      copiaAutomaticaSiToca(ref.read(databaseProvider)).ignore();
    });
  }

  /// Abre lo que pidió NB Hub Mobile (Spotlight o tablero) o un widget, si lo hay.
  Future<void> _rutaDeFuera() async {
    String? ruta = await rutaPendiente();
    if (ruta == null || !mounted) return;
    if (ruta.startsWith('/leer/')) {
      final String id = ruta.substring(6);
      final Edicion? e = await ref.read(databaseProvider).edicion(id);
      if (!mounted) return;
      // Sin el archivo en el teléfono, su ficha ofrece descargarlo o leerlo del PC.
      if (e == null) {
        ruta = '/biblioteca';
      } else if (e.ruta == null &&
          !ref.read(syncRepositoryProvider).enCache(e)) {
        ruta = '/libro/$id';
      }
    } else if (ruta == '/escucha' && ref.read(escuchaProvider) == null) {
      ruta = '/audiolibros';
    }
    final GoRouter router = ref.read(appRouterProvider);
    if (rutaActiva(router) == ruta) return;
    if (ruta == '/biblioteca' || ruta == '/audiolibros') {
      router.go(ruta);
    } else {
      router.push(ruta).ignore();
    }
  }

  @override
  void dispose() {
    _ciclo?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String tema = ref.watch(themeControllerProvider);
    final NbLenguaje lenguaje = ref.watch(lenguajeProvider);
    final Idioma preferido = ref.watch(idiomaControllerProvider);
    final Idioma idioma = idiomaActivo;
    final GoRouter router = ref.watch(appRouterProvider);
    ref.watch(syncProvider.select((EstadoSync s) => s.pc));
    return MaterialApp.router(
      // La clave por idioma reconstruye el árbol al cambiarlo: los textos se
      // resuelven con [tr] al construir, no se guardan en constantes.
      key: ValueKey<Idioma>(idioma),
      title: 'NB Books',
      locale: localeDe(idioma),
      supportedLocales: const <Locale>[
        Locale('es'),
        Locale('en'),
        Locale('pt'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      localeResolutionCallback: (Locale? l, Iterable<Locale> _) {
        if (preferido == Idioma.sistema && l != null) {
          fijarIdioma(Idioma.sistema, delSistema: l);
        }
        return localeDe(idiomaActivo);
      },
      debugShowCheckedModeBanner: false,
      theme: NbTheme.build(tema, lenguaje),
      // Las barras del sistema, del color de la app y con sus iconos legibles: con
      // los tres botones, Android ponía detrás una franja clara.
      builder: (BuildContext context, Widget? hijo) {
        final bool claro = nbThemeByKey(tema).brightness == Brightness.light;
        final Brightness iconos = claro ? Brightness.dark : Brightness.light;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: iconos,
            statusBarBrightness: claro ? Brightness.light : Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: iconos,
            systemNavigationBarContrastEnforced: false,
          ),
          child: hijo!,
        );
      },
      routerConfig: router,
    );
  }
}
