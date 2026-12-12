import 'dart:async';

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';

/// Restaura el desplazamiento cuando la lista ya tiene contenido suficiente.
class ScrollPersistido extends ConsumerStatefulWidget {
  const ScrollPersistido({
    super.key,
    required this.clave,
    required this.child,
    this.controlador,
    this.cargarAlRestaurar,
  });

  final String clave;
  final Widget child;
  final ScrollController? controlador;
  final VoidCallback? cargarAlRestaurar;

  @override
  ConsumerState<ScrollPersistido> createState() => _ScrollPersistidoState();
}

class _ScrollPersistidoState extends ConsumerState<ScrollPersistido> {
  late final ScrollController _control =
      widget.controlador ?? ScrollController();
  double? _pendiente;
  bool _intervenido = false;
  String get _ajuste => 'scroll.${widget.clave}';

  @override
  void initState() {
    super.initState();
    unawaited(
      ref.read(databaseProvider).ajuste(_ajuste).then((String? valor) {
        if (!mounted || _intervenido) return;
        _pendiente = double.tryParse(valor ?? '');
        _restaurar();
      }),
    );
  }

  void _restaurar() {
    final double? destino = _pendiente;
    if (!mounted || destino == null || _control.positions.length != 1) return;
    final ScrollPosition p = _control.position;
    if (!p.hasContentDimensions) return;
    if (p.maxScrollExtent < destino) {
      widget.cargarAlRestaurar?.call();
      return;
    }
    _pendiente = null;
    p.jumpTo(destino);
  }

  @override
  void dispose() {
    if (widget.controlador == null) _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (ScrollMetricsNotification n) {
          if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _restaurar());
          }
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (ScrollNotification n) {
            if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
            if (n is UserScrollNotification &&
                n.direction != ScrollDirection.idle) {
              _intervenido = true;
              _pendiente = null;
            }
            if (n is ScrollEndNotification && _pendiente == null) {
              unawaited(
                ref
                    .read(databaseProvider)
                    .fijarAjuste(
                      _ajuste,
                      n.metrics.pixels
                          .clamp(0.0, n.metrics.maxScrollExtent)
                          .toString(),
                    ),
              );
            }
            return false;
          },
          child: PrimaryScrollController(
            controller: _control,
            automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
            child: widget.child,
          ),
        ),
      );
}
