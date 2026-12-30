import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'librero.dart';

/// El color de un lomo: el que manda en su portada, con un título que se lea. Las
/// mismas cuentas que `ui/librero/color.ts` en NB Books.
typedef Rgb = (double r, double g, double b);

class Tintas {
  const Tintas(this.fondo, this.segundo, this.titulo, this.enSegundo);
  final ui.Color fondo;

  /// Para la etiqueta, los nervios y los filetes.
  final ui.Color segundo;

  /// El título sobre [fondo].
  final ui.Color titulo;

  /// El título sobre [segundo].
  final ui.Color enSegundo;
}

const Rgb _crema = (250, 241, 220);
const Rgb _tinta = (24, 18, 14);

double _luminancia(Rgb x) {
  double c(double v) {
    final double s = v / 255;
    return s <= 0.03928
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * c(x.$1) + 0.7152 * c(x.$2) + 0.0722 * c(x.$3);
}

double contraste(Rgb a, Rgb b) {
  final double x = _luminancia(a);
  final double y = _luminancia(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

Rgb _mezclar(Rgb a, Rgb b, double k) => (
  a.$1 + (b.$1 - a.$1) * k,
  a.$2 + (b.$2 - a.$2) * k,
  a.$3 + (b.$3 - a.$3) * k,
);

ui.Color _color(Rgb c) =>
    ui.Color.fromARGB(255, c.$1.round(), c.$2.round(), c.$3.round());

/// Aparta el color de los tonos medios hasta que uno de los dos títulos se lea.
(Rgb fondo, Rgb titulo) _legible(Rgb fondo) {
  final bool claro = contraste(fondo, _crema) >= contraste(fondo, _tinta);
  final Rgb letra = claro ? _crema : _tinta;
  final Rgb hacia = claro ? (0, 0, 0) : (255, 255, 255);
  Rgb c = fondo;
  // Con margen sobre 4,5: el brillo del lomo aclara un poco lo que hay debajo.
  for (int k = 0; k < 14 && contraste(c, letra) < 6; k++) {
    c = _mezclar(c, hacia, 0.08);
  }
  return (c, letra);
}

/// Una tela o una piel nunca son tan vivas como la tinta de una portada.
Rgb _tenida(Rgb c) {
  final double gris = c.$1 * 0.3 + c.$2 * 0.59 + c.$3 * 0.11;
  final double viveza =
      (math.max(c.$1, math.max(c.$2, c.$3)) -
          math.min(c.$1, math.min(c.$2, c.$3))) /
      255;
  return _mezclar(c, (gris, gris, gris), 0.1 + viveza * 0.28);
}

Tintas tintasDe(Rgb uno, Rgb dos) {
  final (Rgb fondo, Rgb titulo) = _legible(_tenida(uno));
  final Rgb otro = _tenida(dos);
  // Si los dos se confunden, el segundo es el mismo color, más hondo o más claro.
  final Rgb base = contraste(fondo, otro) >= 1.5
      ? otro
      : _mezclar(fondo, titulo, titulo == _crema ? 0.3 : 0.2);
  final (Rgb segundo, Rgb enSegundo) = _legible(base);
  return Tintas(
    _color(fondo),
    _color(segundo),
    _color(titulo),
    _color(enSegundo),
  );
}

/// Los dos colores que más pesan en una imagen RGBA, a favor de los vivos.
(Rgb, Rgb)? dominantes(Uint8List datos) {
  final Map<int, List<double>> cubos = <int, List<double>>{};
  for (int i = 0; i + 3 < datos.length; i += 4) {
    if (datos[i + 3] < 128) {
      continue;
    }
    final int r = datos[i];
    final int g = datos[i + 1];
    final int b = datos[i + 2];
    final List<double> c = cubos.putIfAbsent(
      ((r >> 5) << 6) | ((g >> 5) << 3) | (b >> 5),
      () => <double>[0, 0, 0, 0, 0],
    );
    c[0] +=
        0.35 +
        (math.max(r, math.max(g, b)) - math.min(r, math.min(g, b))) / 255;
    c[1] += r;
    c[2] += g;
    c[3] += b;
    c[4] += 1;
  }
  if (cubos.isEmpty) {
    return null;
  }
  final List<List<double>> orden = cubos.values.toList()
    ..sort((List<double> a, List<double> b) => b[0].compareTo(a[0]));
  Rgb medio(List<double> c) => (c[1] / c[4], c[2] / c[4], c[3] / c[4]);
  final Rgb primero = medio(orden.first);
  for (final List<double> x in orden.skip(1).take(11)) {
    final Rgb c = medio(x);
    final double lejos =
        (c.$1 - primero.$1).abs() +
        (c.$2 - primero.$2).abs() +
        (c.$3 - primero.$3).abs();
    if (lejos > 120) {
      return (primero, c);
    }
  }
  return (primero, primero);
}

const List<Rgb> _telas = <Rgb>[
  (112, 34, 38),
  (30, 58, 88),
  (36, 74, 56),
  (122, 84, 36),
  (74, 44, 82),
  (52, 56, 64),
  (142, 70, 40),
  (28, 82, 90),
  (196, 180, 146),
];
const Rgb _oro = (206, 168, 92);

/// Las de un libro sin portada: una tela de encuadernar, siempre la misma.
Tintas tintasDeTela(String titulo) =>
    tintasDe(_telas[huellaDe(titulo) % _telas.length], _oro);

const int _tope = 600;
final Map<String, Tintas> _sabidas = <String, Tintas>{};

Tintas? tintasSabidas(String ruta) => _sabidas[ruta];

/// Las que da una portada, o nulo si no se puede leer.
Future<Tintas?> tintasDePortada(String ruta) async {
  final Tintas? ya = _sabidas[ruta];
  if (ya != null) {
    return ya;
  }
  try {
    final ui.Codec codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromFilePath(ruta),
      getTargetSize: (int _, int _) =>
          const ui.TargetImageSize(width: 24, height: 36),
    );
    final ui.Image imagen = (await codec.getNextFrame()).image;
    final ByteData? datos = await imagen.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    imagen.dispose();
    codec.dispose();
    final (Rgb, Rgb)? dos = datos == null
        ? null
        : dominantes(datos.buffer.asUint8List());
    if (dos == null) {
      return null;
    }
    if (_sabidas.length >= _tope) {
      _sabidas.remove(_sabidas.keys.first);
    }
    return _sabidas[ruta] = tintasDe(dos.$1, dos.$2);
  } catch (_) {
    return null;
  }
}
