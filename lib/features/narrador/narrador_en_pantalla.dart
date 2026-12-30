import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/i18n/i18n.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/widgets/app_icons.dart';
import '../library/application/tintas_de_lomo.dart';
import 'ajustes_del_narrador.dart';
import 'escenario.dart';

/// Quien narra, en pantalla: un personaje que lee en su sala lo que está sonando. El
/// dibujo es el de NB Books, empaquetado en `assets/narrador/` (ver
/// `tool/exportar_narrador.mjs`), en una vista web sin red ni navegación.
///
/// Es un adorno de la voz y no un control: el lector de pantalla no lo ve, porque lo
/// que dice el globo ya está en el libro. Lo que se toca encima es de la app.
class NarradorEnPantalla extends ConsumerStatefulWidget {
  const NarradorEnPantalla({
    super.key,
    required this.escenario,
    required this.sonando,
    this.frase = '',
    this.velocidad = 1,
    this.avance,
    this.portada,
    this.conAjustes = true,
    this.alTocar,
    this.encima,
  });

  final Escenario escenario;
  final bool sonando;

  /// Lo que se está diciendo, o vacío si no se sabe.
  final String frase;
  final double velocidad;

  /// Por dónde va la frase, de 0 a 1, si la voz lo sabe. Si no, se calcula.
  final double? avance;

  /// La portada del libro: sus colores son los del que tiene en las manos.
  final String? portada;

  /// Si lleva el botón para personalizarlo.
  final bool conAjustes;
  final VoidCallback? alTocar;

  /// Un control más, junto al de personalizarlo.
  final Widget? encima;

  @override
  ConsumerState<NarradorEnPantalla> createState() => _NarradorEnPantallaState();
}

class _NarradorEnPantallaState extends ConsumerState<NarradorEnPantalla> {
  late final WebViewController _web;
  bool _lista = false;
  Tintas? _tintas;

  /// Lo último que se le dijo: solo se manda lo que cambia.
  Map<String, Object?> _dicho = const <String, Object?>{};

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (NavigationRequest r) =>
              r.url.startsWith('file:') || r.url.startsWith('about:')
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
          onPageFinished: (_) {
            if (mounted) setState(() => _lista = true);
          },
        ),
      )
      ..loadFlutterAsset('assets/narrador/narrador.html');
    _colorear();
  }

  @override
  void didUpdateWidget(NarradorEnPantalla anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.portada != widget.portada) {
      _colorear();
    }
  }

  void _colorear() {
    final String? ruta = widget.portada;
    _tintas = null;
    if (ruta != null) {
      unawaited(
        tintasDePortada(ruta).then((Tintas? t) {
          if (mounted && ruta == widget.portada) setState(() => _tintas = t);
        }),
      );
    }
  }

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';

  void _poner(NbColors c, bool quieto) {
    final Tintas? t = _tintas;
    final Map<String, Object?> ahora = <String, Object?>{
      'escenario': widget.escenario.guardado,
      'frase': widget.frase,
      'sonando': widget.sonando,
      'velocidad': widget.velocidad,
      'avance': widget.avance,
      if (t != null) 'libro': '${_hex(t.fondo)} ${_hex(t.segundo)}',
      'quieto': quieto,
      'colores': '${_hex(c.bg2)} ${_hex(c.text)} ${_hex(c.line2)}',
    };
    final Map<String, Object?> cambios = <String, Object?>{
      for (final MapEntry<String, Object?> x in ahora.entries)
        if (!_dicho.containsKey(x.key) || _dicho[x.key] != x.value)
          x.key: x.key == 'libro' || x.key == 'colores'
              ? (x.value! as String).split(' ')
              : x.value,
    };
    if (cambios.isEmpty) return;
    _dicho = ahora;
    unawaited(_web.runJavaScript('narrador.poner(${jsonEncode(cambios)})'));
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    if (_lista) _poner(c, MediaQuery.disableAnimationsOf(context));
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ColoredBox(color: c.bg3),
        ExcludeSemantics(
          child: IgnorePointer(child: WebViewWidget(controller: _web)),
        ),
        if (widget.alTocar != null)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: widget.alTocar,
          ),
        if (widget.conAjustes)
          Positioned(
            right: 8,
            bottom: 8,
            child: Row(
              children: <Widget>[
                ?widget.encima,
                IconButton.filledTonal(
                  tooltip: tr('Personalizar al narrador'),
                  icon: const Icon(AppIcons.sliders, size: 20),
                  onPressed: () => ajustarNarrador(context),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
