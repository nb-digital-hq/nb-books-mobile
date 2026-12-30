import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/app_icons.dart';
import '../../shared/widgets/portada.dart';
import '../../shared/widgets/round_button.dart';
import '../../shared/widgets/sheet.dart';
import '../../shared/widgets/sub_header.dart';
import '../library/application/biblioteca.dart';
import '../narrador/escenario.dart';
import '../narrador/narrador_en_pantalla.dart';
import 'audiolibro.dart';
import 'escucha.dart';

/// La vista de escucha: la portada, el texto que se ilumina según suena y los
/// controles, siempre en el mismo sitio.
class EscuchaScreen extends ConsumerStatefulWidget {
  const EscuchaScreen({super.key});

  @override
  ConsumerState<EscuchaScreen> createState() => _EscuchaScreenState();
}

class _EscuchaScreenState extends ConsumerState<EscuchaScreen> {
  bool _conTexto = true;

  void _capitulos(Escucha e) => unawaited(
    mostrarHojaMenu<void>(
      context,
      builder: (BuildContext hoja) {
        final NbColors c = hoja.nb;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (int i, Capitulo k) in e.detalle.capitulos.indexed)
              ListTile(
                selected: i == e.indiceDeCapitulo,
                selectedColor: c.accent,
                title: Text(k.titulo),
                trailing: Text(
                  reloj(k.hastaMs - k.desdeMs),
                  style: TextStyle(color: c.text3),
                ),
                onTap: () {
                  Navigator.pop(hoja);
                  unawaited(ref.read(escuchaProvider.notifier).irA(k.desdeMs));
                },
              ),
          ],
        );
      },
    ),
  );

  void _leerAqui(Escucha e) {
    final Map<String, dynamic>? donde = e.detalle.locatorEn(e.ms);
    if (e.edicion == null || donde == null) return;
    // Se pasa de escuchar a leer: la voz se calla, como en el PC.
    unawaited(ref.read(escuchaProvider.notifier).pausar());
    unawaited(context.push('/leer/${e.edicion!.id}', extra: donde));
  }

  // La clave lo conserva al pasar de compartir la pantalla a ocuparla.
  final GlobalKey _claveDelNarrador = GlobalKey();

  Widget _narrador(Escucha e, Escenario escenario) {
    final int i = e.indiceDeFrase;
    final Frase? f = i < 0 ? null : e.detalle.frases[i];
    return NarradorEnPantalla(
      key: _claveDelNarrador,
      escenario: escenario,
      sonando: e.sonando,
      frase: f?.texto ?? '',
      velocidad: e.velocidad,
      avance: f == null
          ? null
          : ((e.ms - f.desdeMs) / math.max(1, f.hastaMs - f.desdeMs)).clamp(
              0,
              1,
            ),
      portada: e.edicion?.rutaPortada,
    );
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final Escucha? e = ref.watch(escuchaProvider);
    if (e == null) {
      return Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(child: SubHeader(title: tr('Audiolibros'))),
      );
    }
    final bool hayTexto = e.detalle.frases.isNotEmpty;
    final Escenario escenario =
        ref.watch(escenarioProvider).value ?? const Escenario();
    final bool texto = _conTexto && hayTexto;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SubHeader(
              title: e.titulo,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    tooltip: escenario.visible
                        ? tr('Quitar al narrador')
                        : tr('Ver al narrador'),
                    isSelected: escenario.visible,
                    onPressed: () => ref
                        .read(databaseProvider)
                        .fijarAjuste(
                          kEscenario,
                          escenario.con(visible: !escenario.visible).guardado,
                        ),
                    icon: Icon(
                      escenario.visible
                          ? AppIcons.narratorOn
                          : AppIcons.narrator,
                      color: escenario.visible ? c.accent : c.text,
                    ),
                  ),
                  if (hayTexto)
                    IconButton(
                      tooltip: _conTexto
                          ? tr('Ver la portada')
                          : tr('Ver el texto'),
                      onPressed: () => setState(() => _conTexto = !_conTexto),
                      icon: Icon(
                        _conTexto ? AppIcons.image : AppIcons.notes,
                        color: c.text,
                      ),
                    ),
                  if (e.detalle.capitulos.length > 1)
                    IconButton(
                      tooltip: tr('Capítulos'),
                      onPressed: () => _capitulos(e),
                      icon: Icon(AppIcons.toc, color: c.text),
                    ),
                ],
              ),
            ),
            Expanded(
              child: _ConControles(
                controles: _Controles(e: e, alLeer: () => _leerAqui(e)),
                child: !escenario.visible
                    ? (texto ? const TextoQueSuena() : _Caratula(e))
                    : texto
                    ? _Dividida(
                        narrador: _narrador(e, escenario),
                        libro: const TextoQueSuena(junto: true),
                      )
                    : _narrador(e, escenario),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Los controles debajo de lo que suena o, con el teléfono tumbado, a su lado: abajo se
/// llevarían media pantalla.
class _ConControles extends StatelessWidget {
  const _ConControles({required this.controles, required this.child});
  final Widget controles;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints caja) {
      final bool alLado =
          caja.maxWidth > caja.maxHeight && caja.maxHeight < 480;
      return Flex(
        direction: alLado ? Axis.horizontal : Axis.vertical,
        children: <Widget>[
          Expanded(child: child),
          if (alLado)
            SizedBox(
              width: math.min(360, caja.maxWidth * 0.42),
              child: Center(child: SingleChildScrollView(child: controles)),
            )
          else
            controles,
        ],
      );
    },
  );
}

/// El narrador y el texto a la vez: arriba y abajo en vertical, lado a lado si es ancha.
class _Dividida extends StatelessWidget {
  const _Dividida({required this.narrador, required this.libro});
  final Widget narrador;
  final Widget libro;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints caja) => Flex(
      direction: caja.maxWidth > caja.maxHeight
          ? Axis.horizontal
          : Axis.vertical,
      children: <Widget>[
        Expanded(flex: 9, child: narrador),
        Expanded(flex: 11, child: libro),
      ],
    ),
  );
}

class _Caratula extends StatelessWidget {
  const _Caratula(this.e);
  final Escucha e;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final String autor = e.edicion == null ? '' : autoresDe(e.edicion!);
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 12),
      child: Column(
        children: <Widget>[
          Expanded(
            child: Center(
              child: Portada(
                titulo: e.titulo,
                autor: autor,
                ruta: e.edicion?.rutaPortada,
                radio: 10,
              ),
            ),
          ),
          if (autor.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                autor,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, color: c.text2),
              ),
            ),
          if (e.detalle.frases.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                tr(
                  'Se preparó antes de poder iluminar el texto. Vuelve a prepararlo en el PC para seguirlo.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.4, color: c.text3),
              ),
            ),
        ],
      ),
    );
  }
}

/// El texto por párrafos, con la frase que suena iluminada. Sigue a la voz hasta que
/// la persona lo mueve; entonces espera a que pida volver.
class TextoQueSuena extends ConsumerStatefulWidget {
  const TextoQueSuena({super.key, this.junto = false});

  /// Si va pegado al narrador, sin el aire de arriba que lleva a pantalla completa.
  final bool junto;

  @override
  ConsumerState<TextoQueSuena> createState() => _TextoQueSuenaState();
}

class _TextoQueSuenaState extends ConsumerState<TextoQueSuena> {
  /// A qué altura se queda lo que suena.
  double get _alto => widget.junto ? 0.08 : 0.3;

  /// El párrafo que se pinta en el centro: la lista crece desde él hacia los dos
  /// lados, así que ir a cualquier punto no obliga a medir los miles de antes.
  late int _centro;
  late List<({int primera, List<Frase> frases})> _parrafos;
  String? _de;
  bool _suelto = false;
  Key _lista = UniqueKey();
  final GlobalKey _suena = GlobalKey();
  final Map<int, TapGestureRecognizer> _toques = <int, TapGestureRecognizer>{};

  int _parrafoDe(int frase) {
    int bajo = 0;
    int alto = _parrafos.length - 1;
    while (bajo < alto) {
      final int medio = (bajo + alto + 1) >> 1;
      if (_parrafos[medio].primera <= frase) {
        bajo = medio;
      } else {
        alto = medio - 1;
      }
    }
    return bajo;
  }

  /// Lleva la vista a la frase que suena, si se salió de la franja cómoda. Se sigue
  /// la frase y no el párrafo: hay párrafos más altos que el teléfono.
  void _seguir({bool deGolpe = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _suelto || _parrafos.isEmpty) return;
      final int i = ref.read(escuchaProvider)?.indiceDeFrase ?? -1;
      if (i < 0) return;
      final BuildContext? donde = _suena.currentContext;
      final RenderObject? texto = donde?.findRenderObject();
      if (donde == null || texto is! RenderParagraph) {
        // Un salto lejos: se vuelve a pintar alrededor de donde suena.
        final int parrafo = _parrafoDe(i);
        if (parrafo == _centro && deGolpe) return;
        setState(() {
          _centro = parrafo;
          _lista = UniqueKey();
        });
        _seguir(deGolpe: true);
        return;
      }
      final ({int primera, List<Frase> frases}) p = _parrafos[_parrafoDe(i)];
      int desde = 0;
      for (int j = 0; j < i - p.primera; j++) {
        desde += p.frases[j].texto.length + 1;
      }
      final List<TextBox> cajas = texto.getBoxesForSelection(
        TextSelection(
          baseOffset: desde,
          extentOffset: desde + p.frases[i - p.primera].texto.length,
        ),
      );
      if (cajas.isEmpty) return;
      final Rect caja = cajas
          .map((TextBox b) => b.toRect())
          .reduce((Rect a, Rect b) => a.expandToInclude(b));
      final RenderAbstractViewport vista = RenderAbstractViewport.of(texto);
      double en(double sitio) =>
          vista.getOffsetToReveal(texto, sitio, rect: caja).offset;
      final ScrollPosition pos = Scrollable.of(donde).position;
      if (pos.pixels <= en(0.1) && pos.pixels >= en(0.75)) return;
      final double destino = en(
        0.3,
      ).clamp(pos.minScrollExtent, pos.maxScrollExtent);
      if (deGolpe || MediaQuery.disableAnimationsOf(context)) {
        pos.jumpTo(destino);
      } else {
        unawaited(
          pos.animateTo(
            destino,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    for (final TapGestureRecognizer t in _toques.values) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final (String, int)? actual = ref.watch(
      escuchaProvider.select(
        (Escucha? e) => e == null ? null : (e.libro.id, e.indiceDeFrase),
      ),
    );
    final Escucha? e = ref.read(escuchaProvider);
    if (e == null || actual == null) return const SizedBox.shrink();
    if (_de != e.libro.id) {
      _de = e.libro.id;
      _parrafos = e.detalle.parrafos;
      _centro = _parrafoDe(math.max(0, actual.$2));
      _suelto = false;
      _seguir(deGolpe: true);
    }
    ref.listen<int>(
      escuchaProvider.select((Escucha? e) => e?.indiceDeFrase ?? -1),
      (int? antes, int ahora) {
        if (ahora >= 0) _seguir();
      },
    );
    Widget parrafo(int i) => _parrafo(c, i, actual.$2);
    const Key centro = ValueKey<String>('centro');
    return Stack(
      children: <Widget>[
        NotificationListener<UserScrollNotification>(
          onNotification: (UserScrollNotification n) {
            if (!_suelto) setState(() => _suelto = true);
            return false;
          },
          child: CustomScrollView(
            key: _lista,
            center: centro,
            anchor: _alto,
            slivers: <Widget>[
              SliverList.builder(
                itemCount: _centro,
                itemBuilder: (_, int i) => parrafo(_centro - 1 - i),
              ),
              SliverList.builder(
                key: centro,
                itemCount: _parrafos.length - _centro,
                itemBuilder: (_, int i) => parrafo(_centro + i),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 160)),
            ],
          ),
        ),
        if (_suelto)
          Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            child: Center(
              child: FilledButton.tonal(
                onPressed: () {
                  setState(() => _suelto = false);
                  _seguir();
                },
                child: Text(tr('Volver a lo que suena')),
              ),
            ),
          ),
      ],
    );
  }

  Widget _parrafo(NbColors c, int i, int suena) {
    final ({int primera, List<Frase> frases}) p = _parrafos[i];
    final bool aqui = suena >= p.primera && suena < p.primera + p.frases.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
      child: Text.rich(
        key: aqui ? _suena : null,
        TextSpan(
          children: <InlineSpan>[
            for (final (int j, Frase f) in p.frases.indexed)
              TextSpan(
                text: j == p.frases.length - 1 ? f.texto : '${f.texto} ',
                recognizer: _toque(f.desdeMs),
                style: TextStyle(
                  color: p.primera + j == suena ? c.text : c.text2,
                  backgroundColor: p.primera + j == suena ? c.soft : null,
                ),
              ),
          ],
        ),
        style: const TextStyle(
          fontFamily: NbFonts.display,
          fontSize: 19,
          height: 1.5,
        ),
      ),
    );
  }

  /// Se guardan entre pintados: soltarlos a cada frase se comería el toque que
  /// coincidiera con el cambio.
  TapGestureRecognizer _toque(int ms) =>
      _toques[ms] ??= TapGestureRecognizer()
        ..onTap = () {
          setState(() => _suelto = false);
          unawaited(ref.read(escuchaProvider.notifier).irA(ms));
        };
}

class _Controles extends ConsumerStatefulWidget {
  const _Controles({required this.e, required this.alLeer});
  final Escucha e;
  final VoidCallback alLeer;

  @override
  ConsumerState<_Controles> createState() => _ControlesState();
}

class _ControlesState extends ConsumerState<_Controles> {
  /// Por dónde se arrastra. Mientras, el audio sigue donde estaba.
  double? _arrastre;

  void _velocidades() => unawaited(
    mostrarHojaMenu<void>(
      context,
      builder: (BuildContext hoja) => Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final double v in kVelocidades)
            ListTile(
              title: Text(velocidadLegible(v)),
              trailing: v == widget.e.velocidad
                  ? Icon(AppIcons.check, color: hoja.nb.accent)
                  : null,
              onTap: () {
                Navigator.pop(hoja);
                unawaited(ref.read(escuchaProvider.notifier).fijarVelocidad(v));
              },
            ),
        ],
      ),
    ),
  );

  void _sueno() {
    final EscuchaController control = ref.read(escuchaProvider.notifier);
    unawaited(
      mostrarHojaMenu<void>(
        context,
        builder: (BuildContext hoja) {
          Widget opcion(String texto, VoidCallback hacer) => ListTile(
            title: Text(texto),
            onTap: () {
              Navigator.pop(hoja);
              hacer();
            },
          );
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (widget.e.sueno != null)
                opcion(
                  tr('Quitar el temporizador'),
                  () => control.dormir(null),
                ),
              for (final int m in kMinutosDeSueno)
                opcion(
                  tr('{n} minutos', <String, Object?>{'n': m}),
                  () => control.dormirEn(m),
                ),
              if (widget.e.detalle.capitulos.length > 1)
                opcion(
                  tr('Al acabar el capítulo'),
                  control.dormirAlAcabarElCapitulo,
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final Escucha e = widget.e;
    final EscuchaController control = ref.read(escuchaProvider.notifier);
    final double total = math.max(1, e.libro.duracionMs).toDouble();
    final double donde = (_arrastre ?? e.ms.toDouble()).clamp(0, total);
    final bool conCapitulos = e.detalle.capitulos.length > 1;
    final TextStyle cifra = TextStyle(
      fontSize: 12.5,
      color: c.text2,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
      decoration: BoxDecoration(
        color: c.bg2,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (e.capitulo != null)
            Text(
              e.capitulo!.titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: NbFonts.ui,
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: c.text,
              ),
            ),
          Slider(
            value: donde,
            max: total,
            semanticFormatterCallback: (double v) => reloj(v.round()),
            onChanged: (double v) => setState(() => _arrastre = v),
            onChangeEnd: (double v) {
              setState(() => _arrastre = null);
              unawaited(control.irA(v.round()));
            },
          ),
          Padding(
            // El margen que se reserva el deslizador para su pulgar.
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(reloj(donde.round()), style: cifra),
                Text('-${reloj((total - donde).round())}', style: cifra),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              IconButton(
                tooltip: tr('Capítulo anterior'),
                onPressed: conCapitulos
                    ? () => control.cambiarCapitulo(-1)
                    : null,
                icon: const Icon(AppIcons.prevChapter, size: 28),
              ),
              IconButton(
                tooltip: tr('Volver 15 segundos'),
                onPressed: () => control.saltar(-15),
                icon: const _Salto(segundos: 15, atras: true),
              ),
              Semantics(
                button: true,
                label: e.sonando ? tr('Pausar') : tr('Reproducir'),
                child: RoundButton(
                  icon: e.sonando ? AppIcons.pause : AppIcons.play,
                  size: 64,
                  iconSize: 34,
                  primary: true,
                  onTap: control.alternar,
                ),
              ),
              IconButton(
                tooltip: tr('Adelantar 30 segundos'),
                onPressed: () => control.saltar(30),
                icon: const _Salto(segundos: 30, atras: false),
              ),
              IconButton(
                tooltip: tr('Capítulo siguiente'),
                onPressed: conCapitulos
                    ? () => control.cambiarCapitulo(1)
                    : null,
                icon: const Icon(AppIcons.nextChapter, size: 28),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: TextButton(
                  onPressed: _velocidades,
                  child: Text(
                    velocidadLegible(e.velocidad),
                    maxLines: 1,
                    semanticsLabel:
                        '${tr('Velocidad')} ${velocidadLegible(e.velocidad)}',
                  ),
                ),
              ),
              Flexible(
                flex: 2,
                child: TextButton.icon(
                  style: _apretado,
                  onPressed: _sueno,
                  icon: const Icon(AppIcons.sleep, size: 20),
                  label: Text(
                    e.quedaDeSuenoMs == null
                        ? tr('Dormir')
                        : reloj(e.quedaDeSuenoMs!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              Flexible(
                flex: 2,
                child: TextButton.icon(
                  style: _apretado,
                  onPressed: e.edicion?.ruta == null || e.detalle.marcas.isEmpty
                      ? null
                      : widget.alLeer,
                  icon: const Icon(AppIcons.read, size: 20),
                  label: Text(
                    tr('Leer aquí'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tres botones en una fila de teléfono: con el margen normal, el texto no cabe.
final ButtonStyle _apretado = TextButton.styleFrom(
  padding: const EdgeInsets.symmetric(horizontal: 8),
);

/// La flecha de saltar con sus segundos dentro.
class _Salto extends StatelessWidget {
  const _Salto({required this.segundos, required this.atras});
  final int segundos;
  final bool atras;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: <Widget>[
      Transform.flip(flipX: !atras, child: const Icon(AppIcons.jump, size: 34)),
      Padding(
        padding: const EdgeInsets.only(top: 3),
        child: ExcludeSemantics(
          child: Text(
            '$segundos',
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              fontFamily: NbFonts.ui,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    ],
  );
}

/// La barra que acompaña a lo que suena en cualquier pestaña.
class BarraDeEscucha extends ConsumerWidget {
  const BarraDeEscucha({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Escucha? e = ref.watch(escuchaProvider);
    if (e == null) return const SizedBox.shrink();
    final NbColors c = context.nb;
    final EscuchaController control = ref.read(escuchaProvider.notifier);
    return Material(
      color: c.bg2,
      child: InkWell(
        onTap: () => context.push('/escucha'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            LinearProgressIndicator(
              value: (e.ms / math.max(1, e.libro.duracionMs)).clamp(0, 1),
              minHeight: 2,
              color: c.accent,
              backgroundColor: c.line,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 7, 4, 7),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 30,
                    child: Portada(
                      titulo: e.titulo,
                      ruta: e.edicion?.rutaPortada,
                      radio: 3,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          e.titulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: NbFonts.ui,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                        Text(
                          e.ms >= e.libro.duracionMs
                              ? tr('Terminado')
                              : e.capitulo?.titulo ??
                                    '-${reloj(e.libro.duracionMs - e.ms)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: c.text2),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Volver 15 segundos'),
                    onPressed: () => control.saltar(-15),
                    icon: const _Salto(segundos: 15, atras: true),
                  ),
                  IconButton(
                    tooltip: e.sonando ? tr('Pausar') : tr('Reproducir'),
                    onPressed: control.alternar,
                    icon: Icon(
                      e.sonando ? AppIcons.pause : AppIcons.play,
                      size: 30,
                      color: c.accent,
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Cerrar el audiolibro'),
                    onPressed: control.cerrar,
                    icon: Icon(AppIcons.close, size: 20, color: c.text2),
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
