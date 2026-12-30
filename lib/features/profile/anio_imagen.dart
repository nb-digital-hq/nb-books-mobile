import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_theme.dart';
import 'anio.dart';

/// Lo que lleva la imagen del año, ya escrito en el idioma de la interfaz.
@immutable
class ContenidoDeImagen {
  const ContenidoDeImagen({
    required this.titulo,
    required this.cifra,
    required this.detalle,
    required this.datos,
    required this.casillas,
    required this.portadas,
    required this.frase,
  });

  final String titulo;

  /// La cifra grande y lo que cuenta.
  final String cifra;
  final String detalle;
  final List<({String valor, String nombre})> datos;
  final List<Casilla> casillas;
  final List<ui.Image> portadas;
  final FraseDelAnio? frase;
}

const double _ancho = 1080;
const double _margen = 84;
const double _entrePortadas = 16;

Size medidasDeImagen({required bool vertical}) =>
    Size(_ancho, vertical ? 1920 : 1080);

/// Las portadas descargadas, a un tamaño que baste para la imagen.
Future<List<ui.Image>> cargarPortadas(Iterable<String?> rutas) async {
  final List<ui.Image> l = <ui.Image>[];
  for (final String? r in rutas) {
    if (r == null) continue;
    try {
      final ui.Codec codec = await ui.instantiateImageCodec(
        await File(r).readAsBytes(),
        targetWidth: 300,
      );
      l.add((await codec.getNextFrame()).image);
      codec.dispose();
    } catch (_) {
      // Una portada que no se lee no va en la imagen.
    }
  }
  return l;
}

/// La imagen como PNG. No sale del teléfono: se guarda donde se diga.
Future<Uint8List> pngDelAnio(
  ContenidoDeImagen contenido,
  NbColors c, {
  required bool vertical,
}) async {
  final ui.PictureRecorder r = ui.PictureRecorder();
  final Size medidas = medidasDeImagen(vertical: vertical);
  PintorDelAnio(contenido, c, vertical: vertical).paint(Canvas(r), medidas);
  final ui.Picture dibujo = r.endRecording();
  final ui.Image imagen = await dibujo.toImage(
    medidas.width.toInt(),
    medidas.height.toInt(),
  );
  dibujo.dispose();
  final ByteData? datos = await imagen.toByteData(
    format: ui.ImageByteFormat.png,
  );
  imagen.dispose();
  return datos!.buffer.asUint8List();
}

/// Dibuja la imagen del año, con la misma composición que la del PC.
///
/// Va de arriba abajo con un cursor y cada bloque dice cuánto ocupa: así el mismo
/// código sirve para los dos formatos y una frase larga no pisa lo de abajo.
class PintorDelAnio extends CustomPainter {
  const PintorDelAnio(this.contenido, this.c, {required this.vertical});

  final ContenidoDeImagen contenido;
  final NbColors c;
  final bool vertical;

  @override
  bool shouldRepaint(PintorDelAnio v) =>
      v.contenido != contenido || v.c != c || v.vertical != vertical;

  TextPainter _texto(
    String texto,
    Color color,
    double cuerpo, {
    FontWeight peso = FontWeight.w400,
    String familia = NbFonts.ui,
    double ancho = double.infinity,
    int renglones = 1,
    double? alto,
  }) => TextPainter(
    text: TextSpan(
      text: texto,
      style: TextStyle(
        color: color,
        fontSize: cuerpo,
        fontWeight: peso,
        fontFamily: familia,
        height: alto,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: renglones,
    ellipsis: '…',
  )..layout(maxWidth: ancho);

  /// Baja el cuerpo hasta que el texto quepa en el ancho.
  TextPainter _ajustado(
    String texto,
    Color color,
    double cuerpo,
    double ancho, {
    FontWeight peso = FontWeight.w400,
    String familia = NbFonts.ui,
  }) {
    double actual = cuerpo;
    TextPainter p = _texto(texto, color, actual, peso: peso, familia: familia);
    while (actual > 24 && p.width > ancho) {
      actual -= 4;
      p = _texto(texto, color, actual, peso: peso, familia: familia);
    }
    return p.width > ancho
        ? _texto(
            texto,
            color,
            actual,
            peso: peso,
            familia: familia,
            ancho: ancho,
          )
        : p;
  }

  /// Pinta el texto con su línea base en [y].
  void _enBase(Canvas canvas, TextPainter p, double x, double y) => p.paint(
    canvas,
    Offset(x, y - p.computeDistanceToActualBaseline(TextBaseline.alphabetic)),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final double alto = medidasDeImagen(vertical: vertical).height;
    canvas.save();
    canvas.scale(size.width / _ancho);
    const double util = _ancho - _margen * 2;
    final bool alta = vertical;

    canvas.drawRect(Rect.fromLTWH(0, 0, _ancho, alto), Paint()..color = c.bg);
    final Rect cielo = Rect.fromLTWH(0, 0, _ancho, alto * 0.6);
    canvas.drawRect(
      cielo,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color.lerp(c.bg, c.accent, 0.24)!, c.bg],
        ).createShader(cielo),
    );

    // La marca, abajo; lo demás no puede pasar de aquí.
    _enBase(
      canvas,
      _texto('NB Books', c.text2, 30, peso: FontWeight.w600),
      _margen,
      alto - _margen + 10,
    );
    final double suelo = alto - _margen - 50;

    double y = _margen + (alta ? 60 : 24);
    _enBase(
      canvas,
      _ajustado(
        contenido.titulo,
        c.text,
        alta ? 60 : 48,
        util,
        peso: FontWeight.w600,
        familia: NbFonts.display,
      ),
      _margen,
      y,
    );

    // La cifra grande con lo que cuenta al lado, o debajo si no cabe.
    y += alta ? 250 : 176;
    final TextPainter cifra = _ajustado(
      contenido.cifra,
      c.accent,
      alta ? 240 : 170,
      util,
      peso: FontWeight.w700,
      familia: NbFonts.display,
    );
    _enBase(canvas, cifra, _margen - 6, y);
    final TextPainter detalle = _texto(
      contenido.detalle,
      c.text,
      alta ? 46 : 38,
      peso: FontWeight.w500,
    );
    final double tras = _margen + cifra.width + 24;
    if (tras + detalle.width <= _ancho - _margen) {
      _enBase(canvas, detalle, tras, y);
    } else {
      y += alta ? 70 : 56;
      _enBase(canvas, detalle, _margen, y);
    }

    y += alta ? 110 : 76;
    final double columna = util / math.max(1, contenido.datos.length);
    for (final (int i, ({String valor, String nombre}) d)
        in contenido.datos.indexed) {
      final double x = _margen + i * columna;
      _enBase(
        canvas,
        _ajustado(
          d.valor,
          c.text,
          alta ? 52 : 42,
          columna - 20,
          peso: FontWeight.w700,
        ),
        x,
        y,
      );
      _enBase(
        canvas,
        _ajustado(d.nombre, c.text2, alta ? 28 : 26, columna - 20),
        x,
        y + (alta ? 44 : 38),
      );
    }

    y += alta ? 120 : 84;
    y = _calendario(canvas, y, util) + (alta ? 70 : 48);

    // Lo que queda se reparte: la frase reserva lo suyo y las portadas, el resto.
    final FraseDelAnio? f = contenido.frase;
    final TextPainter? frase = f == null
        ? null
        : _texto(
            f.texto,
            c.text,
            alta ? 40 : 32,
            familia: NbFonts.display,
            ancho: util - 36,
            renglones: alta ? 5 : 3,
            alto: 1.4,
          );
    final double altoDeFrase = frase == null ? 0 : frase.height + 56;
    final double para = suelo - y - altoDeFrase - (frase == null ? 0 : 50);
    final bool hay = contenido.portadas.isNotEmpty && para >= 110;
    final double altoDePortadas = hay
        ? _altoDeRejilla(contenido.portadas.length, util, para)
        : 0;
    // Lo que sobre se reparte entre los huecos, para que no quede todo abajo.
    final double aire = ((para - altoDePortadas) / 3).clamp(0, 90);
    y += aire;
    if (hay) {
      _portadas(canvas, y, util, para);
      y += altoDePortadas + 50 + aire;
    }
    if (frase != null && y + altoDeFrase <= suelo + 20) {
      canvas.drawRect(
        Rect.fromLTWH(_margen, y, 6, altoDeFrase - 8),
        Paint()..color = c.accent,
      );
      frase.paint(canvas, Offset(_margen + 36, y));
      _enBase(
        canvas,
        _ajustado(f!.de, c.text2, 28, util - 36, peso: FontWeight.w500),
        _margen + 36,
        y + frase.height + 38,
      );
    }
    canvas.restore();
  }

  double _calendario(Canvas canvas, double arriba, double util) {
    final int semanas = (contenido.casillas.lastOrNull?.semana ?? 52) + 1;
    final double paso = util / semanas;
    for (final Casilla x in contenido.casillas) {
      canvas.drawRect(
        Rect.fromLTWH(
          _margen + x.semana * paso,
          arriba + x.fila * paso,
          paso - 3,
          paso - 3,
        ),
        Paint()..color = colorDeNivel(c, x.nivel),
      );
    }
    return arriba + 7 * paso;
  }

  void _portadas(Canvas canvas, double arriba, double util, double alto) {
    final ({int columnas, int filas, double lado}) r = rejillaDePortadas(
      contenido.portadas.length,
      util,
      alto,
    );
    for (final (int i, ui.Image imagen)
        in contenido.portadas.take(r.columnas * r.filas).indexed) {
      final Rect hueco = Rect.fromLTWH(
        _margen + (i % r.columnas) * (r.lado + _entrePortadas),
        arriba + (i ~/ r.columnas) * (r.lado * 1.5 + _entrePortadas),
        r.lado,
        r.lado * 1.5,
      );
      canvas.save();
      canvas.clipRRect(
        RRect.fromRectAndRadius(hueco, const Radius.circular(8)),
      );
      paintImage(
        canvas: canvas,
        rect: hueco,
        image: imagen,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      );
      canvas.restore();
    }
  }
}

/// El color de un día según lo que se leyó.
Color colorDeNivel(NbColors c, int nivel) => nivel == 0
    ? c.text.withValues(alpha: 0.1)
    : c.accent.withValues(
        alpha: const <double>[0.35, 0.55, 0.78, 1][nivel - 1],
      );

/// Cuántas portadas van por fila para llenar el hueco sin deformarlas: la que las
/// deja más grandes de entre las que caben todas, o la fila más ancha si no caben.
({int columnas, int filas, double lado}) rejillaDePortadas(
  int cuantas,
  double ancho,
  double alto,
) {
  ({int columnas, int filas, double lado}) mejor = (
    columnas: 1,
    filas: 1,
    lado: 0,
  );
  for (int columnas = 1; columnas <= 12; columnas++) {
    final int filas = (cuantas / columnas).ceil();
    final double porAncho =
        (ancho - _entrePortadas * (columnas - 1)) / columnas;
    final double porAlto =
        (alto - _entrePortadas * (filas - 1)) / filas * 2 / 3;
    final double lado = math
        .min(math.min(porAncho, porAlto), 293)
        .floorToDouble();
    if (lado > mejor.lado) {
      mejor = (columnas: columnas, filas: filas, lado: lado);
    }
  }
  if (mejor.lado >= 72) return mejor;
  const int columnas = 10;
  final double lado = ((ancho - _entrePortadas * (columnas - 1)) / columnas)
      .floorToDouble();
  final int filas = math.max(
    1,
    ((alto + _entrePortadas) / (lado * 1.5 + _entrePortadas)).floor(),
  );
  return (columnas: columnas, filas: filas, lado: lado);
}

double _altoDeRejilla(int cuantas, double ancho, double alto) {
  final ({int columnas, int filas, double lado}) r = rejillaDePortadas(
    cuantas,
    ancho,
    alto,
  );
  final int usadas = math.min(r.filas, (cuantas / r.columnas).ceil());
  return usadas * r.lado * 1.5 + (usadas - 1) * _entrePortadas;
}
