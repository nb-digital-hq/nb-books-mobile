import 'package:flutter/widgets.dart';

/// Una fila que se desliza a lo ancho y mide de alto lo que miden sus hijos. Con un alto
/// fijo, al agrandar la letra del teléfono el texto saldría cortado.
class FilaHorizontal extends StatelessWidget {
  const FilaHorizontal({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
    this.separacion = 8,
  });

  final List<Widget> children;
  final EdgeInsets padding;
  final double separacion;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: separacion,
        children: children,
      ),
    ),
  );
}
