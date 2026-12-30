import 'package:material_ui/material_ui.dart';

import '../../core/i18n/i18n.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_estilo.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/app_icons.dart';

/// El marco de una sesión o de una tanda de retos: por dónde va y cómo salir.
class MarcoDePractica extends StatelessWidget {
  const MarcoDePractica({
    super.key,
    required this.titulo,
    required this.cuenta,
    required this.avance,
    required this.child,
    this.pie,
  });

  final String titulo;
  final String cuenta;

  /// De 0 a 1.
  final double avance;
  final Widget child;
  final Widget? pie;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 18, 4),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: tr('Salir'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(AppIcons.close, color: c.text),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: NbFonts.display,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                  ),
                  Text(
                    cuenta,
                    style: TextStyle(
                      fontFamily: NbFonts.ui,
                      fontWeight: FontWeight.w700,
                      color: c.text2,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: LinearProgressIndicator(
                value: avance.clamp(0, 1),
                minHeight: 4,
                color: c.accent,
                backgroundColor: c.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // A todo el ancho: con textos cortos, la tarjeta se quedaría centrada.
            Expanded(
              child: SizedBox(width: double.infinity, child: child),
            ),
            if (pie != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: pie,
              ),
          ],
        ),
      ),
    );
  }
}

/// Las opciones de una pregunta. Al saberse la correcta se marca con un icono
/// además del color.
class OpcionesDePregunta extends StatelessWidget {
  const OpcionesDePregunta({
    super.key,
    required this.opciones,
    required this.elegida,
    required this.correcta,
    required this.alElegir,
  });

  final List<String> opciones;
  final int? elegida;

  /// La correcta, cuando ya se puede decir.
  final int? correcta;
  final ValueChanged<int> alElegir;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    return Column(
      children: <Widget>[
        for (final (int i, String texto) in opciones.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Builder(
              builder: (BuildContext context) {
                final bool esCorrecta = correcta == i;
                final bool fallada =
                    correcta != null && elegida == i && !esCorrecta;
                final Color borde = esCorrecta
                    ? c.accent
                    : fallada
                    ? c.text2
                    : c.line;
                return Semantics(
                  selected: elegida == i,
                  child: Material(
                    color: esCorrecta ? c.soft : c.bg2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        context.estilo.radioFila,
                      ),
                      side: BorderSide(
                        color: borde,
                        width: esCorrecta ? 1.5 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: correcta == null ? () => alElegir(i) : null,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: <Widget>[
                            SizedBox(
                              width: 24,
                              child: esCorrecta
                                  ? Icon(
                                      AppIcons.done,
                                      size: 20,
                                      color: c.accent,
                                      semanticLabel: tr('La correcta'),
                                    )
                                  : fallada
                                  ? Icon(
                                      AppIcons.close,
                                      size: 20,
                                      color: c.text2,
                                    )
                                  : Text(
                                      '${i + 1}',
                                      style: TextStyle(
                                        fontFamily: NbFonts.ui,
                                        fontWeight: FontWeight.w800,
                                        color: c.text3,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                texto,
                                style: TextStyle(
                                  fontFamily: NbFonts.ui,
                                  fontSize: 15,
                                  height: 1.35,
                                  color:
                                      correcta == null || esCorrecta || fallada
                                      ? c.text
                                      : c.text3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// El final de una sesión o de una tanda, con lo que se puede hacer después.
class FinDePractica extends StatelessWidget {
  const FinDePractica({
    super.key,
    required this.titulo,
    required this.texto,
    required this.acciones,
  });

  final String titulo;
  final String texto;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
              child: Icon(AppIcons.done, size: 36, color: c.accent),
            ),
            const SizedBox(height: 18),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: NbFonts.display,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: c.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: c.text2, height: 1.4),
            ),
            const SizedBox(height: 24),
            for (final Widget w in acciones)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(width: double.infinity, child: w),
              ),
          ],
        ),
      ),
    );
  }
}

/// Una caja de Estudio, con su título y lo que la explica.
class CajaDeEstudio extends StatelessWidget {
  const CajaDeEstudio({
    super.key,
    this.titulo,
    this.detalle,
    required this.child,
  });

  final String? titulo;
  final String? detalle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      padding: const EdgeInsets.all(16),
      decoration: context.estilo.tarjeta(c),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (titulo != null)
            Text(
              titulo!,
              style: TextStyle(
                fontFamily: NbFonts.ui,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: c.text,
              ),
            ),
          if (detalle != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              detalle!,
              style: TextStyle(fontSize: 13, color: c.text2, height: 1.4),
            ),
          ],
          if (titulo != null) const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
