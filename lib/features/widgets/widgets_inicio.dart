import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/i18n.dart';
import '../../core/i18n/idioma_controller.dart';
import '../../data/db/database.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/theme/theme_controller.dart';
import '../audiobooks/audiolibro.dart';
import '../audiobooks/escucha.dart';
import '../library/application/biblioteca.dart';
import '../library/application/estantes.dart';
import '../library/presentation/libro_widgets.dart' show porcentajeLegible;
import '../profile/perfil.dart' show duracionLegible;

/// Los widgets de la pantalla de inicio de Android: «Seguir leyendo» y «Audiolibro».
///
/// Aquí se decide qué dicen, con las mismas reglas que Inicio y ya traducido; Android solo lo
/// pinta (`android/.../widget/Widgets.kt`). Se les manda algo solo cuando cambia lo que
/// enseñan: por eso los minutos y el avance van redondeados.
typedef DatosDeWidget = ({
  String rotulo,
  String titulo,
  String linea,
  String dato,
  int avance,
  String? portada,
  String ruta,
  String boton,
  bool sonando,
  bool vacio,
});

/// Lo que enseña «Seguir leyendo». Nulo mientras se lee la base: es mejor lo de antes que un
/// «no hay nada» de un instante.
final Provider<DatosDeWidget?> lecturaDeWidgetProvider =
    Provider<DatosDeWidget?>((Ref ref) {
      ref.watch(idiomaControllerProvider);
      if (!ref.watch(edicionesProvider).hasValue ||
          !ref.watch(posicionesProvider).hasValue) {
        return null;
      }
      final Map<String, (double, String)> avance = ref.watch(avanceProvider);
      final Edicion? e = filtrarYOrdenar(
        ref.watch(librosVisiblesProvider),
        avance,
        Filtro.enCurso,
        Orden.leidos,
      ).firstOrNull;
      if (e == null) {
        return (
          rotulo: 'NB Books',
          titulo: tr('Tu próximo libro te espera'),
          linea: tr('Toca para ver tu biblioteca'),
          dato: '',
          avance: 0,
          portada: null,
          ruta: '/biblioteca',
          boton: tr('Biblioteca'),
          sonando: false,
          vacio: true,
        );
      }
      final double leido = avance[e.id]?.$1 ?? 0;
      return (
        rotulo: tr('Seguir leyendo'),
        titulo: e.titulo,
        linea: autoresDe(e),
        dato: porcentajeLegible(leido),
        avance: leido >= 0.9999 ? 100 : (leido * 100).floor().clamp(0, 99),
        portada: e.rutaPortada,
        ruta: '/leer/${e.id}',
        boton: tr('Continuar'),
        sonando: false,
        vacio: false,
      );
    });

/// El audiolibro que se seguiría al pulsar reproducir: lo último a medias o, sin nada
/// empezado, uno que esté en el teléfono.
Audiolibro? audiolibroPorSeguir(List<Audiolibro> todos) {
  final Iterable<Audiolibro> aqui = todos.where(
    (Audiolibro a) => a.ruta != null && !a.terminado,
  );
  Audiolibro? ultimo;
  for (final Audiolibro a in aqui) {
    if (a.escuchadoEn == null) continue;
    if (ultimo == null || a.escuchadoEn!.compareTo(ultimo.escuchadoEn!) > 0) {
      ultimo = a;
    }
  }
  return ultimo ?? aqui.firstOrNull;
}

DatosDeWidget _deEscucha(Escucha e) {
  final int dura = e.libro.duracionMs;
  return (
    rotulo: tr('Audiolibro'),
    titulo: e.titulo,
    linea: e.capitulo?.titulo ?? '',
    dato: tr('Quedan {t}', <String, Object?>{
      't': duracionLegible(((dura - e.ms).clamp(0, dura) / 60000).ceil()),
    }),
    avance: dura <= 0 ? 0 : (e.ms * 100 / dura).round().clamp(0, 100),
    portada: e.edicion?.rutaPortada,
    ruta: '/escucha',
    boton: e.sonando ? tr('Pausar') : tr('Reproducir'),
    sonando: e.sonando,
    vacio: false,
  );
}

/// Lo que enseña «Audiolibro».
final Provider<DatosDeWidget?> escuchaDeWidgetProvider =
    Provider<DatosDeWidget?>((Ref ref) {
      ref.watch(idiomaControllerProvider);
      final DatosDeWidget? viva = ref.watch(
        escuchaProvider.select(
          (Escucha? e) => e == null ? null : _deEscucha(e),
        ),
      );
      if (viva != null) return viva;
      final List<Audiolibro>? todos = ref.watch(audiolibrosProvider).value;
      final List<Edicion>? libros = ref.watch(edicionesProvider).value;
      if (todos == null || libros == null) return null;
      final Audiolibro? a = audiolibroPorSeguir(todos);
      if (a == null) {
        return (
          rotulo: tr('Audiolibro'),
          titulo: tr('Tus audiolibros, a un toque'),
          linea: tr('Descarga uno y aparecerá aquí'),
          dato: '',
          avance: 0,
          portada: null,
          ruta: '/audiolibros',
          boton: tr('Audiolibros'),
          sonando: false,
          vacio: true,
        );
      }
      return _deEscucha(
        Escucha(
          libro: a,
          edicion: libros.where((Edicion e) => e.id == a.edicion).firstOrNull,
          detalle: a.detalle == null
              ? const DetalleDeAudiolibro()
              : DetalleDeAudiolibro.de(a.detalle!),
          ms: a.posicionMs,
        ),
      );
    });

/// Une los widgets con la app mientras esta vive.
class WidgetsDeInicio {
  WidgetsDeInicio(this._ref, [MethodChannel? canal])
    : _canal = canal ?? const MethodChannel('com.nbbooks/inicio');

  final Ref _ref;
  final MethodChannel _canal;

  Future<void> iniciar() async {
    _canal.setMethodCallHandler((MethodCall m) async {
      if (m.method == 'orden') await mandar(m.arguments as String? ?? '');
    });
    _ref
      ..onDispose(() => _canal.setMethodCallHandler(null))
      ..listen(
        lecturaDeWidgetProvider,
        (_, DatosDeWidget? d) => _publicar('lectura', d),
        fireImmediately: true,
      )
      ..listen(
        escuchaDeWidgetProvider,
        (_, DatosDeWidget? d) => _publicar('escucha', d),
        fireImmediately: true,
      )
      ..listen(
        themeControllerProvider,
        (_, String t) => _tema(nbThemeByKey(t).colors),
        fireImmediately: true,
      );
    // Lo que se pulsó en el widget con la app cerrada, que es lo que la arrancó.
    final String? orden = await _ordenPendiente();
    if (orden != null) await mandar(orden);
  }

  /// Si la app la arrancaron unos auriculares, el canal llega un momento después que
  /// Dart: se espera, y entonces se repite lo que los widgets no recibieron.
  Future<String?> _ordenPendiente() async {
    for (int intento = 0; ; intento++) {
      try {
        final String? orden = await _canal.invokeMethod<String>(
          'ordenPendiente',
        );
        if (intento > 0) {
          _publicar('lectura', _ref.read(lecturaDeWidgetProvider));
          _publicar('escucha', _ref.read(escuchaDeWidgetProvider));
          _tema(nbThemeByKey(_ref.read(themeControllerProvider)).colors);
        }
        return orden;
      } on PlatformException {
        return null;
      } on MissingPluginException {
        if (!Platform.isAndroid || intento >= 10) return null;
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  /// Obedece un botón del widget. Sin nada abierto, abre lo que el widget enseña.
  Future<void> mandar(String orden) async {
    final EscuchaController mando = _ref.read(escuchaProvider.notifier);
    if (_ref.read(escuchaProvider) == null) {
      if (!const <String>{'alternar', 'atras', 'adelante'}.contains(orden)) {
        return;
      }
      final Audiolibro? a = audiolibroPorSeguir(
        await _ref.read(audiolibrosProvider.future),
      );
      if (a == null || !await mando.abrir(a) || orden == 'alternar') return;
    }
    await switch (orden) {
      'alternar' => mando.alternar(),
      'atras' => mando.saltar(-15),
      'adelante' => mando.saltar(30),
      _ => Future<void>.value(),
    };
  }

  void _publicar(String cual, DatosDeWidget? d) {
    if (d == null) return;
    unawaited(
      _llamar<void>(cual, <String, Object?>{
        'rotulo': d.rotulo,
        'titulo': d.titulo,
        'linea': d.linea,
        'dato': d.dato,
        'avance': d.avance,
        'portada': d.portada,
        'ruta': d.ruta,
        'boton': d.boton,
        'sonando': d.sonando,
        'vacio': d.vacio,
      }),
    );
  }

  void _tema(NbColors c) => unawaited(
    _llamar<void>('tema', <String, int>{
      'fondo': c.bg2.toARGB32(),
      'alta': c.line2.toARGB32(),
      'texto': c.text.toARGB32(),
      'texto2': c.text2.toARGB32(),
      'acento': c.accent.toARGB32(),
      'tinta': c.ink.toARGB32(),
    }),
  );

  /// Sin Android al otro lado (iOS, pruebas) no hay widgets y no pasa nada.
  Future<T?> _llamar<T>(String metodo, [Object? datos]) async {
    try {
      return await _canal.invokeMethod<T>(metodo, datos);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

final Provider<WidgetsDeInicio> widgetsDeInicioProvider =
    Provider<WidgetsDeInicio>((Ref ref) => WidgetsDeInicio(ref));
