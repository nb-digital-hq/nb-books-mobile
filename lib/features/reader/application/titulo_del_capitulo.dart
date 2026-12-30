/// El capítulo de un punto del libro: en el archivo [i] del orden de lectura, a
/// [dentro] de su principio, de 0 a 1.
///
/// Es el último que empieza ahí o antes. Un archivo que el índice no nombra es la
/// continuación del anterior; lo que va antes del primer capítulo no tiene.
String? tituloDelCapitulo(
  Map<String, List<(double, String)>> capitulos,
  List<String> orden,
  int i,
  double dentro,
) {
  for (int k = i < orden.length ? i : orden.length - 1; k >= 0; k--) {
    String? titulo;
    for (final (double desde, String t)
        in capitulos[orden[k]] ?? const <(double, String)>[]) {
      if (k < i || desde <= dentro + 1e-6) {
        titulo = t;
      }
    }
    if (titulo != null) {
      return titulo;
    }
  }
  return null;
}
