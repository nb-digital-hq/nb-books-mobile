import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/i18n.dart';
import '../../../data/db/database.dart';
import '../../../shared/theme/nb_colors.dart';
import '../../../shared/theme/nb_theme.dart';
import '../../offline/descargas.dart';
import '../../profile/perfil.dart';
import '../application/biblioteca.dart';
import '../application/estantes.dart';
import '../application/librero.dart';
import '../application/tintas_de_lomo.dart';
import 'libro_widgets.dart';

/// La luz y la sombra del mueble: la madera es la misma en todos los temas.
const Color _luz = Color(0xFFFFF6E2);
const Color _sombra = Color(0xFF0A0604);

const double _marco = 10;
const double _canto = 16;

String _madera(Madera m, String parte) =>
    'assets/librero/${m.name}-$parte.webp';

/// La biblioteca como un librero: baldas de madera con los lomos de los libros, más
/// gruesos cuanto más largos, y algún adorno. Todo está quieto: solo se levanta el
/// libro que se toca. Las baldas se construyen según se ven.
class SliverLibrero extends StatefulWidget {
  const SliverLibrero({super.key, required this.libros, required this.aspecto});
  final List<Edicion> libros;
  final AspectoDelLibrero aspecto;

  @override
  State<SliverLibrero> createState() => _SliverLibreroState();
}

class _SliverLibreroState extends State<SliverLibrero> {
  (double, int)? _medida;
  List<Balda> _baldas = const <Balda>[];
  late List<Lomo> _lomos = _medir();

  List<Lomo> _medir() => <Lomo>[
    for (final Edicion e in widget.libros)
      lomoDe(id: e.id, serie: e.serie, largo: e.largo),
  ];

  @override
  void didUpdateWidget(SliverLibrero anterior) {
    super.didUpdateWidget(anterior);
    _lomos = _medir();
    _medida = null;
  }

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (BuildContext context, constraints) {
      final double ancho = constraints.crossAxisExtent - _marco * 2;
      final int minimas =
          (constraints.viewportMainAxisExtent / (kHueco + _canto)).floor();
      // Se llama en cada desplazamiento: se reparte solo si cambia la medida.
      if (_medida != (ancho, minimas)) {
        _medida = (ancho, minimas);
        _baldas = repartir(
          _lomos,
          ancho,
          widget.aspecto.decoracion,
          minimas: minimas,
        );
      }
      return SliverList.builder(
        itemCount: _baldas.length + 1,
        itemBuilder: (BuildContext context, int i) => i == 0
            ? _Cornisa(madera: widget.aspecto.madera)
            : _Balda(
                balda: _baldas[i - 1],
                numero: i - 1,
                libros: widget.libros,
                lomos: _lomos,
                madera: widget.aspecto.madera,
              ),
      );
    },
  );
}

DecorationImage _tablon(Madera madera, {int corre = 0}) => DecorationImage(
  image: AssetImage(_madera(madera, 'canto')),
  // A su tamaño: sin esto se encoge hasta caber en la tabla.
  fit: BoxFit.none,
  repeat: ImageRepeat.repeat,
  scale: 1.5,
  alignment: Alignment(-1 + (corre * 0.55) % 2, -1),
  filterQuality: FilterQuality.medium,
);

/// La tabla de arriba.
class _Cornisa extends StatelessWidget {
  const _Cornisa({required this.madera});
  final Madera madera;

  @override
  Widget build(BuildContext context) => Container(
    height: _marco,
    decoration: BoxDecoration(
      image: _tablon(madera),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
    ),
    foregroundDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: _luz.withValues(alpha: 0.35))),
    ),
  );
}

class _Balda extends StatelessWidget {
  const _Balda({
    required this.balda,
    required this.numero,
    required this.libros,
    required this.lomos,
    required this.madera,
  });
  final Balda balda;
  final int numero;
  final List<Edicion> libros;
  final List<Lomo> lomos;
  final Madera madera;

  @override
  Widget build(BuildContext context) {
    final Widget fila = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        if (balda.antes case final Adorno a) Expanded(child: _Dibujo(a)),
        for (int i = balda.desde; i < balda.hasta; i++)
          if (balda.recostado && i == balda.hasta - 1)
            Padding(
              padding: const EdgeInsets.only(left: kRecuesto),
              child: Transform.rotate(
                angle: -7 * math.pi / 180,
                alignment: Alignment.bottomLeft,
                child: _Tomo(edicion: libros[i], lomo: lomos[i]),
              ),
            )
          else
            _Tomo(edicion: libros[i], lomo: lomos[i]),
        for (final Adorno a in balda.despues) Expanded(child: _Dibujo(a)),
      ],
    );
    return SizedBox(
      height: kHueco + _canto,
      child: DecoratedBox(
        // El costado del mueble.
        decoration: BoxDecoration(image: _tablon(madera)),
        child: Column(
          children: <Widget>[
            Container(
              height: kHueco,
              margin: const EdgeInsets.symmetric(horizontal: _marco),
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(_madera(madera, 'fondo')),
                  fit: BoxFit.none,
                  repeat: ImageRepeat.repeatX,
                  scale: 1.2,
                  alignment: Alignment(-1 + (numero * 0.55) % 2, 0),
                  filterQuality: FilterQuality.medium,
                ),
              ),
              child: DecoratedBox(
                // En penumbra hacia arriba y a los lados, donde el mueble la tapa.
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      _sombra.withValues(alpha: 0.62),
                      _sombra.withValues(alpha: 0),
                    ],
                    stops: const <double>[0, 0.34],
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[
                        _sombra.withValues(alpha: 0.46),
                        _sombra.withValues(alpha: 0),
                        _sombra.withValues(alpha: 0),
                        _sombra.withValues(alpha: 0.46),
                      ],
                      stops: const <double>[0, 0.05, 0.95, 1],
                    ),
                  ),
                  child: fila,
                ),
              ),
            ),
            // El tablón: su canto con luz arriba y sombra debajo.
            SizedBox(
              height: _canto,
              width: double.infinity,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  image: _tablon(madera, corre: numero + 1),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        _luz.withValues(alpha: 0.42),
                        _luz.withValues(alpha: 0),
                        _sombra.withValues(alpha: 0),
                        _sombra.withValues(alpha: 0.52),
                      ],
                      stops: const <double>[0, 0.14, 0.62, 1],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dibujo extends StatelessWidget {
  const _Dibujo(this.adorno);
  final Adorno adorno;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: Image.asset(
      'assets/librero/${adorno.name}.webp',
      width: adorno.ancho,
      height: adorno.alto,
      excludeFromSemantics: true,
      filterQuality: FilterQuality.medium,
    ),
  );
}

/// Un libro de canto. Se abre como cualquier otro; al mantenerlo pulsado dice su
/// título entero, que en un lomo no siempre cabe.
class _Tomo extends ConsumerStatefulWidget {
  const _Tomo({required this.edicion, required this.lomo});
  final Edicion edicion;
  final Lomo lomo;

  @override
  ConsumerState<_Tomo> createState() => _TomoState();
}

class _TomoState extends ConsumerState<_Tomo> {
  Tintas? _tintas;
  bool _tocado = false;

  @override
  void initState() {
    super.initState();
    _colorear();
  }

  @override
  void didUpdateWidget(_Tomo anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.edicion.rutaPortada != widget.edicion.rutaPortada ||
        anterior.edicion.titulo != widget.edicion.titulo) {
      _colorear();
    }
  }

  void _colorear() {
    final String? ruta = widget.edicion.rutaPortada;
    _tintas = ruta == null
        ? tintasDeTela(widget.edicion.titulo)
        : tintasSabidas(ruta);
    if (_tintas == null && ruta != null) {
      tintasDePortada(ruta).then((Tintas? t) {
        if (mounted && ruta == widget.edicion.rutaPortada) {
          setState(() => _tintas = t ?? tintasDeTela(widget.edicion.titulo));
        }
      });
    }
  }

  void _tocar(bool v) => setState(() => _tocado = v);

  @override
  Widget build(BuildContext context) {
    final Edicion e = widget.edicion;
    final Lomo lomo = widget.lomo;
    final double? descarga = ref.watch(descargaDe(e.id));
    final double? avance = ref.watch(
      avanceProvider.select(
        (Map<String, (double, String)> m) => siEmpezado(m[e.id]?.$1),
      ),
    );
    final String autor = autoresDe(e);
    final String rotulo = <String>[
      e.titulo,
      if (autor.isNotEmpty) autor,
      if (avance != null)
        avance >= kTerminado ? tr('Terminado') : porcentajeLegible(avance),
    ].join(' · ');
    final bool quieto = MediaQuery.disableAnimationsOf(context);
    final Tintas? t = _tintas;
    return Tooltip(
      message: rotulo,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: rotulo,
        excludeSemantics: true,
        onTap: () => context.push('/libro/${e.id}'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _tocar(true),
          onTapCancel: () => _tocar(false),
          onTap: () {
            _tocar(false);
            context.push('/libro/${e.id}');
          },
          child: AnimatedSlide(
            offset: Offset(0, _tocado ? -0.06 : 0),
            duration: Duration(milliseconds: quieto ? 0 : 110),
            curve: Curves.easeOut,
            child: SizedBox(
              width: lomo.ancho,
              height: lomo.alto,
              // Los colores salen de la portada: hasta saberlos, no hay lomo.
              child: AnimatedOpacity(
                opacity: t == null ? 0 : 1,
                duration: Duration(milliseconds: quieto ? 0 : 160),
                child: t == null
                    ? const SizedBox.expand()
                    : CustomPaint(
                        painter: _PintorDeLomo(
                          lomo.encuadernacion,
                          t,
                          cinta: avance != null && avance < kTerminado
                              ? context.nb.accent
                              : null,
                        ),
                        child: _Rotulado(
                          lomo: lomo,
                          tintas: t,
                          titulo: e.titulo,
                          autor: autor,
                          distintivo: Distintivo.visible(e, descarga)
                              ? Distintivo(edicion: e, descarga: descarga)
                              : null,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lo escrito en el lomo: el título, la autoría si cabe y el estado del archivo.
class _Rotulado extends StatelessWidget {
  const _Rotulado({
    required this.lomo,
    required this.tintas,
    required this.titulo,
    required this.autor,
    this.distintivo,
  });
  final Lomo lomo;
  final Tintas tintas;
  final String titulo;
  final String autor;
  final Widget? distintivo;

  static const double _aire = 10;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.25,
    child: Builder(builder: _escribir),
  );

  Widget _escribir(BuildContext context) {
    final bool etiqueta = lomo.encuadernacion == Encuadernacion.etiqueta;
    final TextScaler escala = MediaQuery.textScalerOf(context);
    final double arriba = switch (lomo.encuadernacion) {
      Encuadernacion.nervios => 27,
      Encuadernacion.bolsillo => 18,
      Encuadernacion.filetes => 15,
      _ => 11,
    };
    final double abajo = distintivo != null
        ? 34
        : lomo.encuadernacion == Encuadernacion.nervios
        ? 27
        : 11;
    final double sitio = lomo.alto - arriba - abajo;

    TextPainter medir(String texto, TextStyle estilo, int renglones) =>
        TextPainter(
          text: TextSpan(text: texto, style: estilo),
          maxLines: renglones,
          ellipsis: '…',
          textDirection: TextDirection.ltr,
          textScaler: escala,
        )..layout(maxWidth: sitio);

    // El título manda: se prueba en letra más pequeña antes que cortarlo.
    // Los renglones salen de lo que cabe a lo ancho con la letra menor.
    final double renglon = escala.scale(11.5) * 1.15;
    final int renglones = ((lomo.ancho - 6) / renglon).floor().clamp(1, 3);
    late TextStyle estilo;
    late double ocupa;
    for (final double cuerpo in <double>[if (renglones > 1) 14.5, 13, 11.5]) {
      estilo = TextStyle(
        fontFamily: NbFonts.display,
        fontSize: cuerpo,
        fontWeight: FontWeight.w700,
        height: 1.15,
        color: etiqueta ? tintas.enSegundo : tintas.titulo,
      );
      final TextPainter p = medir(titulo, estilo, renglones);
      ocupa = p.width;
      final bool cabe = !p.didExceedMaxLines && p.height <= lomo.ancho - 6;
      p.dispose();
      if (cabe) {
        break;
      }
    }
    // La autoría va solo si cabe entera: a medias no dice de quién es.
    final TextStyle deAutor = TextStyle(
      fontFamily: NbFonts.ui,
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
      height: 1.15,
      color: tintas.titulo,
    );
    bool conAutor = false;
    if (distintivo == null && autor.isNotEmpty) {
      final TextPainter p = medir(autor, deAutor, 1);
      conAutor =
          !p.didExceedMaxLines &&
          p.width + ocupa + _aire + (etiqueta ? 24 : 0) <= sitio;
      p.dispose();
    }

    return Padding(
      padding: EdgeInsets.only(
        top: arriba,
        bottom: distintivo != null ? 6 : abajo,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Flexible(
            child: Container(
              width: etiqueta ? double.infinity : null,
              alignment: etiqueta ? Alignment.center : null,
              color: etiqueta ? tintas.segundo : null,
              constraints: etiqueta
                  ? BoxConstraints(
                      maxHeight: math.min(sitio, math.max(ocupa + 24, 84)),
                    )
                  : null,
              child: RotatedBox(
                quarterTurns: 1,
                child: Text(
                  titulo,
                  maxLines: renglones,
                  overflow: TextOverflow.ellipsis,
                  style: estilo,
                ),
              ),
            ),
          ),
          if (distintivo != null)
            distintivo!
          else if (conAutor)
            RotatedBox(quarterTurns: 1, child: Text(autor, style: deAutor)),
        ],
      ),
    );
  }
}

class _PintorDeLomo extends CustomPainter {
  const _PintorDeLomo(this.forma, this.tintas, {this.cinta});
  final Encuadernacion forma;
  final Tintas tintas;

  /// La cinta de un libro empezado, que asoma por arriba.
  final Color? cinta;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect todo = Offset.zero & size;
    final RRect cuerpo = RRect.fromRectAndCorners(
      todo,
      topLeft: const Radius.circular(3),
      topRight: const Radius.circular(3),
    );
    if (cinta != null) {
      canvas.drawRect(
        Rect.fromLTWH(size.width * 0.58, -8, 6, 10),
        Paint()..color = cinta!,
      );
    }
    canvas.save();
    canvas.clipRRect(cuerpo);
    canvas.drawRect(todo, Paint()..color = tintas.fondo);
    final Paint segundo = Paint()..color = tintas.segundo;
    switch (forma) {
      case Encuadernacion.lisa || Encuadernacion.etiqueta:
        break;
      case Encuadernacion.nervios:
        for (final double y in <double>[
          7,
          17,
          size.height - 22,
          size.height - 12,
        ]) {
          final Rect r = Rect.fromLTWH(0, y, size.width, 5);
          canvas.drawRect(
            r,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color.lerp(tintas.segundo, _luz, 0.42)!,
                  tintas.segundo,
                  Color.lerp(tintas.segundo, _sombra, 0.6)!,
                ],
                stops: const <double>[0, 0.45, 1],
              ).createShader(r),
          );
        }
      case Encuadernacion.filetes:
        for (final double y in <double>[
          6,
          9,
          size.height - 10,
          size.height - 7,
        ]) {
          canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), segundo);
        }
      case Encuadernacion.bolsillo:
        canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 12), segundo);
    }
    // El lomo es curvo: luz a un tercio y sombra en los bordes.
    canvas.drawRect(
      todo,
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            _sombra.withValues(alpha: 0.46),
            _sombra.withValues(alpha: 0),
            _luz.withValues(alpha: 0.17),
            _luz.withValues(alpha: 0),
            _sombra.withValues(alpha: 0.42),
          ],
          stops: const <double>[0, 0.16, 0.32, 0.56, 1],
        ).createShader(todo),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 1),
      Paint()..color = _luz.withValues(alpha: 0.34),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PintorDeLomo a) =>
      a.forma != forma || a.tintas != tintas || a.cinta != cinta;
}
