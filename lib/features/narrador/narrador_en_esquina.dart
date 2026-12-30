import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/providers.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_estilo.dart';
import 'escenario.dart';

/// Lo que lo separa del borde y del texto.
const double kAireDelCuadro = 10;

/// La franja con lo que lee, bajo la sala: la misma que `FRANJA` en `tool/narrador`.
const double kFranjaDelCuadro = 52;

/// Lo que mide en una esquina: una parte del lado corto, para que quede sitio al texto.
Size medidaDelCuadro(Size pantalla, Escenario e) {
  final (double parte, double tope) = switch (e.tamano) {
    'pequeno' => (0.34, 180),
    'grande' => (0.54, 300),
    _ => (0.42, 230),
  };
  final double ancho = math.min(pantalla.shortestSide * parte, tope);
  return Size(
    ancho.roundToDouble(),
    (ancho * 0.74 + (e.globo ? kFranjaDelCuadro : 0)).roundToDouble(),
  );
}

/// El narrador en una de las cuatro esquinas de lo que se ve del libro. Se arrastra y, al
/// soltarlo, se queda en la más cercana. Apartar el texto es cosa de quien lo pinta.
class NarradorEnEsquina extends ConsumerStatefulWidget {
  const NarradorEnEsquina({
    super.key,
    required this.escenario,
    required this.medida,
    required this.narrador,
    required this.parar,
  });

  final Escenario escenario;
  final Size medida;
  final Widget narrador;

  /// El botón que calla la voz, siempre a la vista.
  final Widget parar;

  @override
  ConsumerState<NarradorEnEsquina> createState() => _NarradorEnEsquinaState();
}

class _NarradorEnEsquinaState extends ConsumerState<NarradorEnEsquina> {
  /// Cuánto se ha llevado desde su esquina, mientras no se suelta.
  Offset? _llevado;

  void _soltar(Size sitio, Offset origen) {
    final Offset centro =
        origen + _llevado! + widget.medida.center(Offset.zero);
    final String alto = centro.dy < sitio.height / 2 ? 'arriba' : 'abajo';
    final String lado = centro.dx < sitio.width / 2 ? 'izquierda' : 'derecha';
    setState(() => _llevado = null);
    final String esquina = '$alto-$lado';
    if (esquina == widget.escenario.esquina) return;
    unawaited(
      ref
          .read(databaseProvider)
          .fijarAjuste(
            kEscenario,
            widget.escenario.con(esquina: esquina).guardado,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final String esquina = widget.escenario.esquina;
    final Size m = widget.medida;
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints b) {
        final Size sitio = b.biggest;
        final Offset origen = Offset(
          esquina.endsWith('izquierda')
              ? kAireDelCuadro
              : sitio.width - m.width - kAireDelCuadro,
          esquina.startsWith('arriba')
              ? kAireDelCuadro
              : sitio.height - m.height - kAireDelCuadro,
        );
        final Offset donde = origen + (_llevado ?? Offset.zero);
        return Stack(
          children: <Widget>[
            AnimatedPositioned(
              // Pegado al dedo mientras se lleva; al soltarlo, va a su esquina.
              duration:
                  _llevado != null || MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              left: donde.dx,
              top: donde.dy,
              width: m.width,
              height: m.height,
              child: GestureDetector(
                onPanStart: (_) => setState(() => _llevado = Offset.zero),
                onPanUpdate: (DragUpdateDetails d) =>
                    setState(() => _llevado = _llevado! + d.delta),
                onPanEnd: (_) => _soltar(sitio, origen),
                onPanCancel: () => setState(() => _llevado = null),
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      context.estilo.radioFila,
                    ),
                    border: Border.all(color: c.line2, width: 1.5),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      context.estilo.radioFila,
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        widget.narrador,
                        Positioned(right: 0, top: 0, child: widget.parar),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
