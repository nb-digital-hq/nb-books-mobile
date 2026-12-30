import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/audiobooks/escucha_screen.dart';
import '../shared/theme/nb_colors.dart';
import '../shared/theme/nb_estilo.dart';
import '../shared/widgets/bottom_nav.dart';
import 'tab_reselect.dart';
import '../core/i18n/i18n.dart';

/// Qué hacer ante el botón **atrás del sistema** estando en la raíz de una
/// pestaña (sin pantallas apiladas encima). Inicio es la base de todo: desde
/// cualquier otra pestaña, atrás vuelve a Inicio; en Inicio, atrás pide
/// confirmación (un segundo atrás dentro de la ventana sale de la app). Pura y
/// testeable.
enum BackAction { irInicio, confirmarSalida, salir }

BackAction decidirAtras({
  required int indiceActual,
  required bool dentroVentana,
}) {
  if (indiceActual != 0) {
    return BackAction.irInicio;
  }
  return dentroVentana ? BackAction.salir : BackAction.confirmarSalida;
}

/// La carcasa: las pestañas con su barra inferior persistente.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  /// Shell de navegación con estado de go_router (una rama por pestaña).
  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  /// Ventana para el "doble atrás para salir".
  static const Duration _ventanaSalida = Duration(seconds: 2);

  /// Marca del último atrás en Inicio (para detectar el segundo a tiempo).
  DateTime? _ultimoAtras;

  void _onTap(int index) {
    if (index == widget.navigationShell.currentIndex) {
      ref.read(tabReselectProvider.notifier).reseleccionar(index);
    }
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  /// Maneja el atrás del sistema cuando la carcasa es la ruta visible: las
  /// pantallas apiladas encima lo gestionan antes en su propio navegador.
  void _onPop(bool didPop) {
    if (didPop) {
      return;
    }
    final DateTime ahora = DateTime.now();
    final bool dentroVentana =
        _ultimoAtras != null &&
        ahora.difference(_ultimoAtras!) <= _ventanaSalida;
    switch (decidirAtras(
      indiceActual: widget.navigationShell.currentIndex,
      dentroVentana: dentroVentana,
    )) {
      case BackAction.irInicio:
        // Cualquier atrás desde otra pestaña lleva a Inicio (la base de todo).
        _ultimoAtras = null;
        widget.navigationShell.goBranch(0);
      case BackAction.confirmarSalida:
        _ultimoAtras = ahora;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: _ventanaSalida,
              content: Text(tr('Pulsa atrás de nuevo para salir')),
            ),
          );
      case BackAction.salir:
        // Sale de la app (atrás del sistema en Inicio dentro de la ventana).
        SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;

    return PopScope<Object?>(
      // La shell nunca se "popea" sola: el atrás lo decide [_onPop] (volver a
      // Inicio o doble atrás para salir).
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) => _onPop(didPop),
      // Nítido: un velo del color ambiente del tema detrás de pestañas y barra
      // (la barra es transparente y se funde con él), como en el escritorio.
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.bg,
          gradient: context.estilo.fondoAmbiente
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color.alphaBlend(c.ambient.withValues(alpha: 0.16), c.bg),
                    c.bg,
                    Color.alphaBlend(c.ambient.withValues(alpha: 0.10), c.bg),
                  ],
                  stops: const <double>[0, 0.45, 1],
                )
              : null,
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(bottom: false, child: widget.navigationShell),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const BarraDeEscucha(),
              BottomNav(
                currentIndex: widget.navigationShell.currentIndex,
                onTap: _onTap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
