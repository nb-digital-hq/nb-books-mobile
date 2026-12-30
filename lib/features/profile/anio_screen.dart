import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../audiobooks/escucha.dart' show audiolibrosProvider;
import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';
import '../../data/db/database.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_estilo.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/app_icons.dart';
import '../../shared/widgets/chip_pill.dart';
import '../../shared/widgets/portada.dart';
import '../../shared/widgets/sheet.dart';
import '../../shared/widgets/sub_header.dart';
import '../library/application/biblioteca.dart';
import 'anio.dart';
import 'anio_imagen.dart';
import 'perfil.dart';

final StreamProvider<List<Palabra>> _palabras = StreamProvider<List<Palabra>>(
  (Ref ref) => ref.watch(databaseProvider).vigilarVocabulario(),
);

/// Tu año de lectura: los días, lo terminado y una imagen para guardar.
class AnioScreen extends ConsumerStatefulWidget {
  const AnioScreen({super.key});

  @override
  ConsumerState<AnioScreen> createState() => _AnioScreenState();
}

class _AnioScreenState extends ConsumerState<AnioScreen> {
  int? _anio;

  // Cada visita, otra frase; con «Otra frase», la siguiente.
  int _semilla = math.Random().nextInt(1000);

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final List<Sesion>? sesiones = ref.watch(sesionesProvider).value;
    final List<Edicion>? ediciones = ref.watch(edicionesProvider).value;
    final AnioDeLectura? a = sesiones == null || ediciones == null
        ? null
        : calcularAnio(
            ediciones: ediciones,
            sesiones: sesiones,
            posiciones:
                ref.watch(posicionesProvider).value ?? const <Posicion>[],
            anotaciones:
                ref.watch(todasLasAnotacionesProvider).value ??
                const <Anotacion>[],
            vocabulario: ref.watch(_palabras).value ?? const <Palabra>[],
            audiolibros:
                ref.watch(audiolibrosProvider).value ?? const <Audiolibro>[],
            anio: _anio,
          );
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SubHeader(
              title: a == null
                  ? tr('Tu año en libros')
                  : tr('Tu {anio} en libros', <String, Object?>{
                      'anio': a.anio,
                    }),
              trailing: a == null || a.anios.length < 2
                  ? null
                  : TextButton.icon(
                      iconAlignment: IconAlignment.end,
                      onPressed: () => _elegirAnio(a),
                      icon: const Icon(AppIcons.expand, size: 20),
                      label: Text('${a.anio}'),
                    ),
            ),
            Expanded(
              child: a == null
                  ? const SizedBox.shrink()
                  : a.libros == 0
                  ? Center(
                      child: Text(
                        tr(
                          'En {anio} no hay lecturas guardadas.',
                          <String, Object?>{'anio': a.anio},
                        ),
                        style: TextStyle(color: c.text2),
                      ),
                    )
                  : _contenido(c, a),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _elegirAnio(AnioDeLectura a) async {
    final int? y = await mostrarHojaMenu<int>(
      context,
      builder: (BuildContext ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final int x in a.anios)
            ListTile(
              title: Text('$x'),
              trailing: x == a.anio ? const Icon(AppIcons.check) : null,
              onTap: () => Navigator.pop(ctx, x),
            ),
        ],
      ),
    );
    if (y != null && mounted) setState(() => _anio = y);
  }

  /// La cifra grande: los terminados, o el tiempo si no se terminó ninguno.
  (String, String) _principal(AnioDeLectura a) => a.terminados.isEmpty
      ? (duracionLegible(a.minutos), tr('leyendo'))
      : (
          '${a.terminados.length}',
          a.terminados.length == 1
              ? tr('libro terminado')
              : tr('libros terminados'),
        );

  Widget _detalle(NbColors c, (String, String, String?) d) => Container(
    padding: const EdgeInsets.all(14),
    decoration: context.estilo.tarjeta(c, radio: context.estilo.radioFila),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(d.$1, style: TextStyle(fontSize: 12.5, color: c.text2)),
        const SizedBox(height: 6),
        Text(
          d.$2,
          style: TextStyle(
            fontFamily: NbFonts.display,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: c.text,
          ),
        ),
        if (d.$3 case final String nota)
          Text(nota, style: TextStyle(fontSize: 12.5, color: c.text2)),
      ],
    ),
  );

  Widget _contenido(NbColors c, AnioDeLectura a) {
    final MaterialLocalizations l = MaterialLocalizations.of(context);
    final (String cifra, String detalle) = _principal(a);
    final FraseDelAnio? frase = a.frases.isEmpty
        ? null
        : a.frases[_semilla % a.frases.length];
    // Solo lo que hay: una casilla a cero no dice nada.
    final List<(String, String, String?)> detalles =
        <(String, String, String?)>[
          if (a.mejorDia != null)
            (
              tr('El día que más leíste'),
              l.formatShortMonthDay(a.mejorDia!.dia),
              duracionLegible(a.mejorDia!.minutos),
            ),
          if (a.mejorHora != null)
            (
              tr('Tu hora'),
              tr('Hacia las {hora}', <String, Object?>{
                'hora': '${'${a.mejorHora}'.padLeft(2, '0')}:00',
              }),
              null,
            ),
          if (a.mejorDiaDeSemana != null)
            (
              tr('Tu día de la semana'),
              // El 1 de enero de 2024 fue lunes.
              l
                  .formatFullDate(DateTime(2024, 1, 1 + a.mejorDiaDeSemana!))
                  .split(',')
                  .first,
              null,
            ),
          for (final (String nombre, int n) in <(String, int)>[
            (tr('Pasajes marcados'), a.pasajes),
            (tr('Notas escritas'), a.notas),
            (tr('Palabras buscadas'), a.palabras),
            (tr('Audiolibros escuchados'), a.escuchados),
          ])
            if (n > 0) (nombre, '$n', null),
        ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  FittedBox(
                    child: Text(
                      cifra,
                      style: TextStyle(
                        fontFamily: NbFonts.display,
                        fontSize: 68,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                        color: c.accent,
                      ),
                    ),
                  ),
                  Text(
                    detalle,
                    style: TextStyle(
                      fontFamily: NbFonts.ui,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    <String>[
                      if (a.terminados.isNotEmpty)
                        '${duracionLegible(a.minutos)} ${tr('leyendo')}',
                      a.diasConLectura == 1
                          ? tr('Un día con lectura')
                          : tr('{n} días con lectura', <String, Object?>{
                              'n': a.diasConLectura,
                            }),
                      a.libros == 1
                          ? tr('1 libro abierto')
                          : tr('{n} libros abiertos', <String, Object?>{
                              'n': a.libros,
                            }),
                    ].join('\n'),
                    style: TextStyle(color: c.text2, height: 1.5),
                  ),
                ],
              ),
            ),
            if (a.terminados.isNotEmpty)
              ExcludeSemantics(child: _Abanico(a.terminados)),
          ],
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: () => _crearImagen(a, frase),
          icon: const Icon(AppIcons.image, size: 20),
          label: Text(tr('Crear imagen')),
        ),
        const SizedBox(height: 18),
        _caja(c, tr('Día a día'), _Calendario(a)),
        // De dos en dos y del mismo alto; la que queda suelta ocupa la fila.
        for (final (int i, List<(String, String, String?)> par)
            in detalles.slices(2).indexed) ...<Widget>[
          if (i > 0) const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: <Widget>[
                for (final (String, String, String?) d in par)
                  Expanded(child: _detalle(c, d)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (a.conMasTiempo case final LibroDelAnio x)
          _caja(
            c,
            tr('Con el que más tiempo pasaste'),
            InkWell(
              onTap: () => context.push('/libro/${x.edicion.id}'),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 58,
                    child: Portada(
                      titulo: x.edicion.titulo,
                      ruta: x.edicion.rutaPortada,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _nombreYTiempo(
                      c,
                      x.edicion.titulo,
                      autoresDe(x.edicion),
                      x.minutos,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (a.autor case final ({String nombre, int minutos}) x)
          _caja(
            c,
            tr('A quien más leíste'),
            InkWell(
              onTap: () => context.push(
                '/estante/autor/${Uri.encodeComponent(x.nombre)}',
              ),
              child: _nombreYTiempo(c, x.nombre, '', x.minutos),
            ),
          ),
        if (a.terminados.isNotEmpty) _terminados(c, l, a),
        if (frase != null)
          _caja(
            c,
            tr('Algo que marcaste'),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  frase.texto,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 18,
                    height: 1.5,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 10),
                Text(frase.de, style: TextStyle(fontSize: 13, color: c.text2)),
                if (a.frases.length > 1) ...<Widget>[
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => setState(() => _semilla++),
                    child: Text(tr('Otra frase')),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _terminados(NbColors c, MaterialLocalizations l, AnioDeLectura a) {
    final int sobran = math.max(0, a.terminados.length - kMaximoDeTerminados);
    return _caja(
      c,
      tr('Lo que terminaste'),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) => Wrap(
              spacing: 12,
              runSpacing: 14,
              children: <Widget>[
                for (final LibroDelAnio x in a.terminados.skip(sobran))
                  SizedBox(
                    width: (box.maxWidth - 24) / 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Portada(
                          titulo: x.edicion.titulo,
                          ruta: x.edicion.rutaPortada,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          x.edicion.titulo,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                        Text(
                          l.formatShortMonthDay(x.terminado!),
                          style: TextStyle(fontSize: 12, color: c.text3),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (sobran > 0)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                tr('Los últimos {n} de {total}.', <String, Object?>{
                  'n': kMaximoDeTerminados,
                  'total': a.terminados.length,
                }),
                style: TextStyle(fontSize: 13, color: c.text2),
              ),
            ),
        ],
      ),
    );
  }

  Widget _nombreYTiempo(NbColors c, String nombre, String de, int minutos) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            nombre,
            style: TextStyle(
              fontFamily: NbFonts.display,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: c.text,
            ),
          ),
          if (de.isNotEmpty) Text(de, style: TextStyle(color: c.text2)),
          Text(duracionLegible(minutos), style: TextStyle(color: c.text2)),
        ],
      );

  Widget _caja(NbColors c, String titulo, Widget child) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: context.estilo.tarjeta(c),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          titulo,
          style: TextStyle(
            fontFamily: NbFonts.ui,
            fontWeight: FontWeight.w800,
            color: c.text2,
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );

  Future<void> _crearImagen(AnioDeLectura a, FraseDelAnio? frase) {
    final (String cifra, String detalle) = _principal(a);
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ImagenDelAnioScreen(
          anio: a,
          cifra: cifra,
          detalle: detalle,
          frase: frase,
        ),
      ),
    );
  }
}

/// Las tres últimas portadas, una sobre otra.
class _Abanico extends StatelessWidget {
  const _Abanico(this.terminados);
  final List<LibroDelAnio> terminados;

  @override
  Widget build(BuildContext context) {
    final List<LibroDelAnio> tres = terminados
        .skip(math.max(0, terminados.length - 3))
        .toList();
    return SizedBox(
      width: 72 + 26.0 * (tres.length - 1),
      height: 122,
      child: Stack(
        alignment: Alignment.bottomLeft,
        children: <Widget>[
          for (final (int i, LibroDelAnio x) in tres.indexed)
            Positioned(
              left: i * 26,
              bottom: 0,
              width: 72,
              child: Transform.rotate(
                angle: (i - (tres.length - 1) / 2) * 0.09,
                alignment: Alignment.bottomCenter,
                child: Portada(
                  titulo: x.edicion.titulo,
                  ruta: x.edicion.rutaPortada,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// El calendario del año en dos mitades, para que cada día se pueda tocar.
class _Calendario extends StatefulWidget {
  const _Calendario(this.a);
  final AnioDeLectura a;

  @override
  State<_Calendario> createState() => _CalendarioState();
}

class _CalendarioState extends State<_Calendario> {
  int? _dia;

  @override
  void didUpdateWidget(_Calendario viejo) {
    super.didUpdateWidget(viejo);
    if (viejo.a.anio != widget.a.anio) _dia = null;
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final MaterialLocalizations l = MaterialLocalizations.of(context);
    final AnioDeLectura a = widget.a;
    final List<Casilla> todas = casillasDe(a.anio, a.dias);
    final int julio = a.dias.length - 184;
    final int? dia = _dia;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final (int desde, int hasta) in <(int, int)>[
          (0, julio),
          (julio, a.dias.length),
        ]) ...<Widget>[
          _mitad(c, l, todas, desde, hasta),
          const SizedBox(height: 12),
        ],
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                dia == null
                    ? ''
                    : tr('{dia}: {tiempo}', <String, Object?>{
                        'dia': l.formatShortMonthDay(
                          DateTime(a.anio, 1, 1 + dia),
                        ),
                        'tiempo': duracionLegible(a.dias[dia]),
                      }),
                style: TextStyle(fontSize: 13, color: c.text),
              ),
            ),
            ExcludeSemantics(
              child: Row(
                spacing: 4,
                children: <Widget>[
                  Text(
                    tr('Menos'),
                    style: TextStyle(fontSize: 11.5, color: c.text3),
                  ),
                  for (int n = 0; n <= 4; n++)
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: colorDeNivel(c, n),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  Text(
                    tr('Más'),
                    style: TextStyle(fontSize: 11.5, color: c.text3),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _mitad(
    NbColors c,
    MaterialLocalizations l,
    List<Casilla> todas,
    int desde,
    int hasta,
  ) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) {
      final int primera = todas[desde].semana;
      // Las dos mitades con las mismas columnas, para que midan igual.
      final double paso = box.maxWidth / 28;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(16),
            child: Stack(
              children: <Widget>[
                for (int m = 1; m <= 12; m++)
                  if (_inicio(m) case final int i when i >= desde && i < hasta)
                    Positioned(
                      left: (todas[i].semana - primera) * paso,
                      child: Text(
                        _mes(l, m),
                        style: TextStyle(fontSize: 11, color: c.text3),
                      ),
                    ),
              ],
            ),
          ),
          Semantics(
            label: tr('Día a día'),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (TapDownDetails d) {
                final int semana = primera + d.localPosition.dx ~/ paso;
                final int fila = d.localPosition.dy ~/ paso;
                final int i = todas.indexWhere(
                  (Casilla x) => x.semana == semana && x.fila == fila,
                );
                if (i >= desde && i < hasta) setState(() => _dia = i);
              },
              child: CustomPaint(
                size: Size(box.maxWidth, paso * 7),
                painter: _PintorDeDias(
                  todas.sublist(desde, hasta),
                  primera,
                  paso,
                  c,
                  _dia == null ? null : _dia! - desde,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  /// Qué día del año empieza un mes.
  int _inicio(int mes) => DateTime.utc(
    widget.a.anio,
    mes,
  ).difference(DateTime.utc(widget.a.anio)).inDays;

  /// El mes abreviado, que las localizaciones solo dan junto al día.
  String _mes(MaterialLocalizations l, int mes) => l
      .formatShortMonthDay(DateTime(widget.a.anio, mes))
      .split(RegExp(r'[^\p{L}]+', unicode: true))
      .lastWhere((String p) => p.length > 2, orElse: () => '$mes');
}

class _PintorDeDias extends CustomPainter {
  const _PintorDeDias(
    this.casillas,
    this.primera,
    this.paso,
    this.c,
    this.elegido,
  );
  final List<Casilla> casillas;
  final int primera;
  final double paso;
  final NbColors c;
  final int? elegido;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (int i, Casilla x) in casillas.indexed) {
      final RRect r = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          (x.semana - primera) * paso,
          x.fila * paso,
          paso - 2,
          paso - 2,
        ),
        const Radius.circular(2),
      );
      canvas.drawRRect(r, Paint()..color = colorDeNivel(c, x.nivel));
      if (i == elegido) {
        canvas.drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = c.text,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PintorDeDias v) =>
      !listEquals(v.casillas, casillas) ||
      v.paso != paso ||
      v.c != c ||
      v.elegido != elegido;
}

/// La imagen del año antes de guardarla, tal como va a quedar.
class ImagenDelAnioScreen extends StatefulWidget {
  const ImagenDelAnioScreen({
    super.key,
    required this.anio,
    required this.cifra,
    required this.detalle,
    required this.frase,
  });

  final AnioDeLectura anio;
  final String cifra;
  final String detalle;
  final FraseDelAnio? frase;

  @override
  State<ImagenDelAnioScreen> createState() => _ImagenDelAnioScreenState();
}

class _ImagenDelAnioScreenState extends State<ImagenDelAnioScreen> {
  bool _vertical = true;
  bool _conFrase = true;
  bool _conPortadas = true;
  bool _guardando = false;
  List<ui.Image> _portadas = const <ui.Image>[];

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    final List<ui.Image> l = await cargarPortadas(
      widget.anio.terminados
          .skip(
            math.max(0, widget.anio.terminados.length - kMaximoDeTerminados),
          )
          .map((LibroDelAnio x) => x.edicion.rutaPortada),
    );
    if (mounted) {
      setState(() => _portadas = l);
    } else {
      _soltar(l);
    }
  }

  void _soltar(List<ui.Image> l) {
    for (final ui.Image i in l) {
      i.dispose();
    }
  }

  @override
  void dispose() {
    _soltar(_portadas);
    super.dispose();
  }

  String get _titulo =>
      tr('Mi {anio} en libros', <String, Object?>{'anio': widget.anio.anio});

  ContenidoDeImagen get _contenido {
    final AnioDeLectura a = widget.anio;
    return ContenidoDeImagen(
      titulo: _titulo,
      cifra: widget.cifra,
      detalle: widget.detalle,
      datos: <({String valor, String nombre})>[
        if (a.terminados.isNotEmpty)
          (valor: duracionLegible(a.minutos), nombre: tr('leyendo'))
        else
          (
            valor: '${a.libros}',
            nombre: a.libros == 1 ? tr('libro abierto') : tr('libros abiertos'),
          ),
        (
          valor: '${a.diasConLectura}',
          nombre: a.diasConLectura == 1
              ? tr('día con lectura')
              : tr('días con lectura'),
        ),
      ],
      casillas: casillasDe(a.anio, a.dias),
      portadas: _conPortadas ? _portadas : const <ui.Image>[],
      frase: _conFrase ? widget.frase : null,
    );
  }

  Future<void> _guardar() async {
    final NbColors c = context.nb;
    final ScaffoldMessengerState avisos = ScaffoldMessenger.of(context);
    setState(() => _guardando = true);
    try {
      final Uint8List png = await pngDelAnio(
        _contenido,
        c,
        vertical: _vertical,
      );
      final Uri? donde = await FilePicker.saveFile(
        fileName: '$_titulo.png',
        bytes: png,
        mimeType: 'image/png',
      );
      if (donde != null) {
        avisos.showSnackBar(SnackBar(content: Text(tr('Imagen guardada.'))));
      }
    } catch (_) {
      avisos.showSnackBar(
        SnackBar(content: Text(tr('No se pudo crear la imagen.'))),
      );
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final Size medidas = medidasDeImagen(vertical: _vertical);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SubHeader(
              title: tr('Tu año en una imagen'),
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 8,
                ),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: medidas.aspectRatio,
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        border: Border.all(color: c.line2),
                      ),
                      child: Semantics(
                        label: _titulo,
                        child: CustomPaint(
                          painter: PintorDelAnio(
                            _contenido,
                            c,
                            vertical: _vertical,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: Column(
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: <Widget>[
                      ChipPill(
                        label: tr('Vertical'),
                        active: _vertical,
                        onTap: () => setState(() => _vertical = true),
                      ),
                      ChipPill(
                        label: tr('Cuadrada'),
                        active: !_vertical,
                        onTap: () => setState(() => _vertical = false),
                      ),
                      if (_portadas.isNotEmpty)
                        ChipPill(
                          label: tr('Con las portadas'),
                          active: _conPortadas,
                          icon: _conPortadas ? AppIcons.check : null,
                          onTap: () =>
                              setState(() => _conPortadas = !_conPortadas),
                        ),
                      if (widget.frase != null)
                        ChipPill(
                          label: tr('Con la frase'),
                          active: _conFrase,
                          icon: _conFrase ? AppIcons.check : null,
                          onTap: () => setState(() => _conFrase = !_conFrase),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr('Se crea en este teléfono. Solo lleva lo que ves aquí.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: c.text2),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: _guardando ? null : _guardar,
                    child: Text(tr('Guardar imagen')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
