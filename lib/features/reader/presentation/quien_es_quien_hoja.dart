import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/providers.dart';
import '../../../core/i18n/i18n.dart';
import '../../../core/motor/motor.dart';
import '../../../core/utils/ids.dart';
import '../../../data/db/database.dart';
import '../../../shared/theme/nb_colors.dart';
import '../../../shared/theme/nb_estilo.dart';
import '../../../shared/theme/nb_theme.dart';
import '../../../shared/widgets/app_icons.dart';
import '../../library/presentation/libro_widgets.dart' show porcentajeLegible;
import '../../study/practica.dart' show quitarTildes;
import '../../sync/application/sync_controller.dart';
import '../application/quien_es_quien.dart';

const double _alto = 58;
const double _hueco = 56;

/// Cuántos pasajes contesta el motor como mucho.
const int _tope = 60;

/// Abre «Quién es quién» y devuelve el Locator al que ir, si se elige uno.
///
/// [alcance] es lo más lejos que se ha leído: de ahí en adelante no se cuenta
/// nada mientras no se pida.
Future<Map<String, dynamic>?> mostrarQuienEsQuien(
  BuildContext context, {
  required BigInt documento,
  required Edicion edicion,
  required double alcance,
}) => showModalBottomSheet<Map<String, dynamic>>(
  context: context,
  backgroundColor: context.nb.bg2,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (BuildContext ctx) => FractionallySizedBox(
    heightFactor: 0.94,
    child: QuienEsQuien(
      documento: documento,
      edicion: edicion,
      alcance: alcance,
    ),
  ),
);

class QuienEsQuien extends ConsumerStatefulWidget {
  const QuienEsQuien({
    super.key,
    required this.documento,
    required this.edicion,
    required this.alcance,
  });

  final BigInt documento;
  final Edicion edicion;
  final double alcance;

  @override
  ConsumerState<QuienEsQuien> createState() => _QuienEsQuienState();
}

class _QuienEsQuienState extends ConsumerState<QuienEsQuien> {
  late String _corregido = widget.edicion.nombres;
  MundoDelLibro? _mundo;
  bool _entero = false;

  /// El código del fallo al buscar los nombres.
  String? _fallo;
  bool _noGuardado = false;
  String _filtro = '';

  /// El nombre abierto, y el otro con el que se cruza si se ha pedido.
  String? _elegido;
  String? _conQuien;
  List<(Map<String, dynamic>, String)>? _pasajes;

  /// El nombre que se está uniendo a otro.
  String? _uniendo;
  int _pedido = 0;

  double? get _hasta => _entero ? null : widget.alcance;

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    final int este = ++_pedido;
    try {
      final MundoDelLibro m = MundoDelLibro.de(
        await Motor.quienEsQuien(
          widget.documento,
          hasta: _hasta,
          corregido: _corregido,
        ),
      );
      if (!mounted || este != _pedido) return;
      setState(() {
        _mundo = m;
        _fallo = null;
        // Al volver a lo leído, quien solo sale después deja de estar.
        if (!m.nombres.any((NombreDelLibro n) => n.nombre == _elegido)) {
          _elegido = null;
        }
      });
      if (_elegido != null) unawaited(_pedirPasajes());
    } on MotorException catch (e) {
      if (mounted && este == _pedido) setState(() => _fallo = e.codigo);
    }
  }

  Future<void> _pedirPasajes() async {
    final String? nombre = _elegido;
    final String? otro = _conQuien;
    if (nombre == null) return;
    setState(() => _pasajes = null);
    List<(Map<String, dynamic>, String)> lista;
    try {
      lista = await Motor.pasajesDe(
        widget.documento,
        nombre,
        otro: otro,
        hasta: _hasta,
        corregido: _corregido,
      );
    } on MotorException {
      lista = const <(Map<String, dynamic>, String)>[];
    }
    if (mounted && nombre == _elegido && otro == _conQuien) {
      setState(() => _pasajes = lista);
    }
  }

  Future<bool> _corregir(String nombre, Map<String, Object?> cambio) async {
    setState(() => _noGuardado = false);
    try {
      final String nuevo = await Motor.corregirNombre(
        _corregido,
        nombre,
        cambio,
      );
      await ref
          .read(databaseProvider)
          .corregirNombres(
            widget.edicion,
            nombres: nuevo,
            id: nuevoId(),
            nombre: nombre,
            cambio: jsonEncode(cambio),
          );
      if (!mounted) return false;
      _corregido = nuevo;
    } catch (_) {
      if (mounted) setState(() => _noGuardado = true);
      return false;
    }
    unawaited(ref.read(syncProvider.notifier).sincronizar());
    await _cargar();
    return mounted;
  }

  void _abrir(String nombre) {
    setState(() {
      _elegido = nombre;
      _conQuien = null;
    });
    unawaited(_pedirPasajes());
  }

  Future<void> _pulsar(String nombre) async {
    final String? quien = _uniendo;
    if (quien == null) {
      _abrir(nombre);
      return;
    }
    setState(() {
      _uniendo = null;
      _filtro = '';
    });
    if (await _corregir(quien, <String, Object?>{
      'kind': 'merge',
      'into': nombre,
    })) {
      _abrir(nombre);
    }
  }

  /// Atrás dentro del panel antes de cerrarlo.
  void _atras() => setState(() {
    if (_uniendo != null) {
      _elegido = _uniendo;
      _uniendo = null;
    } else {
      _elegido = null;
    }
    _filtro = '';
  });

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final MundoDelLibro? m = _mundo;
    final int indice =
        m?.nombres.indexWhere((NombreDelLibro n) => n.nombre == _elegido) ?? -1;
    final bool dentro = _uniendo != null || indice >= 0;
    return PopScope<Object?>(
      canPop: !dentro,
      onPopInvokedWithResult: (bool salio, _) {
        if (!salio) _atras();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(dentro ? 8 : 18, 0, 18, 8),
            child: Row(
              children: <Widget>[
                if (dentro)
                  IconButton(
                    tooltip: tr('Volver a los nombres'),
                    onPressed: _atras,
                    icon: Icon(AppIcons.back, color: c.text),
                  ),
                Expanded(
                  child: Text(
                    _uniendo != null
                        ? tr(
                            '¿Con quién es el mismo {nombre}?',
                            <String, Object?>{'nombre': _uniendo},
                          )
                        : indice >= 0
                        ? m!.nombres[indice].nombre
                        : tr('Quién es quién'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: NbFonts.display,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: c.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_noGuardado)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
              child: Text(
                tr('No se pudo guardar el cambio. Prueba otra vez.'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: m == null
                ? _espera(c)
                : indice >= 0
                ? _ficha(c, m, indice)
                : _lista(c, m),
          ),
        ],
      ),
    );
  }

  Widget _espera(NbColors c) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (_fallo == null) const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(
            switch (_fallo) {
              null => tr('Buscando los nombres del libro'),
              'FORMAT_UNSUPPORTED' => tr(
                'Este documento no tiene texto del que sacar nombres.',
              ),
              _ => tr('No se pudieron buscar los nombres.'),
            },
            textAlign: TextAlign.center,
            style: TextStyle(color: c.text2),
          ),
          if (_fallo != null && _fallo != 'FORMAT_UNSUPPORTED') ...<Widget>[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () {
                setState(() => _fallo = null);
                unawaited(_cargar());
              },
              child: Text(tr('Reintentar')),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _lista(NbColors c, MundoDelLibro m) {
    final String buscado = quitarTildes(_filtro.trim());
    final List<NombreDelLibro> visibles = <NombreDelLibro>[
      for (final NombreDelLibro n in m.nombres)
        if (n.nombre != _uniendo &&
            (buscado.isEmpty ||
                <String>[
                  n.nombre,
                  ...n.unidos,
                ].any((String x) => quitarTildes(x).contains(buscado))))
          n,
    ];
    final bool conLineas =
        buscado.isEmpty && _uniendo == null && m.cruces.isNotEmpty;
    final TextStyle tenue = TextStyle(
      fontSize: 13,
      color: c.text2,
      height: 1.4,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
      children: <Widget>[
        if (_uniendo != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              tr('Se contarán juntos, con el nombre que elijas.'),
              style: tenue,
            ),
          )
        else if (_entero || m.hasta < 1)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _entero,
            onChanged: (bool v) {
              setState(() => _entero = v);
              unawaited(_cargar());
            },
            title: Text(tr('Ver el libro entero')),
            subtitle: Text(
              _entero
                  ? tr('Puede contarte algo que todavía no has leído.')
                  : '${tr('Hasta donde has leído')} · ${porcentajeLegible(m.hasta)}. ${tr('Quien aún no ha salido no aparece.')}',
            ),
          ),
        if (m.nombres.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: <Widget>[
                Icon(AppIcons.people, size: 34, color: c.text3),
                const SizedBox(height: 14),
                Text(
                  m.hasta < 1
                      ? tr('Todavía no hay nadie')
                      : tr('En este libro no se repite ningún nombre.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: NbFonts.ui,
                    fontWeight: FontWeight.w800,
                    color: c.text,
                  ),
                ),
                if (m.hasta < 1) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    tr(
                      'Los nombres aparecen aquí cuando se repiten en lo que llevas leído.',
                    ),
                    textAlign: TextAlign.center,
                    style: tenue,
                  ),
                ],
              ],
            ),
          )
        else ...<Widget>[
          const SizedBox(height: 4),
          TextField(
            key: ValueKey<bool>(_uniendo != null),
            onChanged: (String v) => setState(() => _filtro = v),
            decoration: InputDecoration(
              prefixIcon: const Icon(AppIcons.search),
              hintText: tr('Buscar un nombre'),
            ),
          ),
          const SizedBox(height: 10),
          if (visibles.isEmpty)
            Text(tr('Ningún nombre coincide.'), style: tenue),
          Stack(
            children: <Widget>[
              Padding(
                padding: EdgeInsets.only(right: conLineas ? _hueco + 6 : 0),
                child: Column(
                  children: <Widget>[
                    for (final NombreDelLibro n in visibles) _fila(c, n),
                  ],
                ),
              ),
              if (conLineas)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Semantics(
                    label: tr(
                      'Las líneas unen a quienes salen en los mismos pasajes.',
                    ),
                    child: CustomPaint(
                      size: Size(_hueco, m.filasConLineas * _alto),
                      painter: _Lineas(m.cruces, c.accent),
                    ),
                  ),
                ),
            ],
          ),
          if (conLineas)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                tr('Las líneas unen a quienes salen en los mismos pasajes.'),
                style: tenue,
              ),
            ),
        ],
        if (m.quitados.isNotEmpty && _uniendo == null) ...<Widget>[
          _rotulo(c, tr('Quitados de la lista')),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final String n in m.quitados)
                ActionChip(
                  avatar: const Icon(AppIcons.refresh, size: 16),
                  label: Text(n),
                  tooltip: tr('Devolver {nombre}', <String, Object?>{
                    'nombre': n,
                  }),
                  onPressed: () =>
                      _corregir(n, const <String, Object?>{'kind': 'reset'}),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _fila(NbColors c, NombreDelLibro n) => SizedBox(
    height: _alto,
    child: InkWell(
      borderRadius: BorderRadius.circular(context.estilo.radioControl),
      onTap: () => _pulsar(n.nombre),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    n.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: NbFonts.ui,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${n.menciones}',
                  semanticsLabel: _menciones(n.menciones),
                  style: TextStyle(fontSize: 13, color: c.text2),
                ),
              ],
            ),
            const SizedBox(height: 7),
            _Franja(n.franja, alto: 5),
          ],
        ),
      ),
    ),
  );

  String _menciones(int n) => tr('{n} menciones', <String, Object?>{'n': n});

  Widget _rotulo(NbColors c, String texto) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      texto,
      style: TextStyle(
        fontFamily: NbFonts.ui,
        fontWeight: FontWeight.w800,
        color: c.text,
      ),
    ),
  );

  Widget _ficha(NbColors c, MundoDelLibro m, int indice) {
    final NombreDelLibro n = m.nombres[indice];
    final List<({int indice, int juntos})> compania = m.companiaDe(indice);
    final List<(Map<String, dynamic>, String)>? pasajes = _pasajes;
    final String? primera = n.primera['title'] as String?;
    return ListView(
      key: ValueKey<String>(n.nombre),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
      children: <Widget>[
        Text(_menciones(n.menciones), style: TextStyle(color: c.text2)),
        if (n.unidos.isNotEmpty)
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  tr('Incluye {lista}', <String, Object?>{
                    'lista': n.unidos.join(', '),
                  }),
                  style: TextStyle(color: c.text2),
                ),
              ),
              TextButton(
                onPressed: () => _corregir(n.nombre, const <String, Object?>{
                  'kind': 'reset',
                }),
                child: Text(tr('Separar')),
              ),
            ],
          ),
        const SizedBox(height: 14),
        Semantics(
          label: tr('Por dónde sale en el libro'),
          child: _Franja(n.franja, alto: 26),
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('Dónde sale por primera vez')),
          subtitle: primera == null || primera.isEmpty ? null : Text(primera),
          trailing: const Icon(AppIcons.chevronRight),
          onTap: () => Navigator.pop(context, n.primera),
        ),
        if (compania.isNotEmpty) ...<Widget>[
          _rotulo(c, tr('Sale con')),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final ({int indice, int juntos}) x in compania)
                Builder(
                  builder: (BuildContext context) {
                    final String nombre = m.nombres[x.indice].nombre;
                    return FilterChip(
                      label: Text('$nombre · ${x.juntos}'),
                      tooltip: tr(
                        'Con {nombre}, {n} pasajes',
                        <String, Object?>{'nombre': nombre, 'n': x.juntos},
                      ),
                      selected: _conQuien == nombre,
                      onSelected: (bool v) {
                        setState(() => _conQuien = v ? nombre : null);
                        unawaited(_pedirPasajes());
                      },
                    );
                  },
                ),
            ],
          ),
        ],
        _rotulo(c, tr('Pasajes')),
        if (pasajes == null)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else ...<Widget>[
          for (final (Map<String, dynamic> l, String texto) in pasajes)
            _pasaje(c, n, l, texto),
          if (pasajes.length >= _tope)
            Text(
              tr('Los primeros {n}.', <String, Object?>{'n': _tope}),
              style: TextStyle(fontSize: 13, color: c.text3),
            ),
        ],
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            if (m.nombres.length > 1)
              OutlinedButton(
                onPressed: () => setState(() {
                  _uniendo = n.nombre;
                  _elegido = null;
                  _filtro = '';
                }),
                child: Text(tr('Es el mismo que otro')),
              ),
            OutlinedButton(
              onPressed: () =>
                  _corregir(n.nombre, const <String, Object?>{'kind': 'hide'}),
              child: Text(tr('Quitar de la lista')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _pasaje(
    NbColors c,
    NombreDelLibro n,
    Map<String, dynamic> l,
    String texto,
  ) {
    final String? titulo = l['title'] as String?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: c.bg3,
        borderRadius: BorderRadius.circular(context.estilo.radioControl),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pop(context, l),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (titulo != null && titulo.isNotEmpty) ...<Widget>[
                  Text(
                    titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: c.text3),
                  ),
                  const SizedBox(height: 4),
                ],
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      for (final ({String texto, bool nombre}) t in senalar(
                        texto,
                        <String>[n.nombre, ...n.unidos, ?_conQuien],
                      ))
                        TextSpan(
                          text: t.texto,
                          style: t.nombre
                              ? TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: c.text,
                                )
                              : null,
                        ),
                    ],
                  ),
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 14.5,
                    height: 1.45,
                    color: c.text2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Por dónde sale un nombre en el libro, de principio a fin.
class _Franja extends StatelessWidget {
  const _Franja(this.tramos, {required this.alto});
  final List<int> tramos;
  final double alto;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(double.infinity, alto),
    painter: _PintorDeFranja(tramos, context.nb.accent),
  );
}

class _PintorDeFranja extends CustomPainter {
  const _PintorDeFranja(this.tramos, this.color);
  final List<int> tramos;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (tramos.isEmpty) return;
    final int mayor = tramos.fold<int>(1, math.max);
    final double paso = size.width / tramos.length;
    for (final (int i, int n) in tramos.indexed) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * paso, 0, paso - 1, size.height),
          const Radius.circular(1),
        ),
        Paint()
          ..color = color.withValues(
            alpha: n == 0 ? 0.12 : 0.4 + 0.6 * n / mayor,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_PintorDeFranja v) =>
      v.tramos != tramos || v.color != color;
}

/// Las líneas que unen a quienes salen juntos, a la derecha de la lista. Se abren
/// más cuanto más lejos están: así las cortas quedan dentro de las largas.
class _Lineas extends CustomPainter {
  const _Lineas(this.cruces, this.color);
  final List<Cruce> cruces;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    int mayor = 1;
    int lejos = 1;
    for (final Cruce x in cruces) {
      mayor = math.max(mayor, x.juntos);
      lejos = math.max(lejos, (x.b - x.a).abs());
    }
    for (final Cruce x in cruces) {
      final double peso = x.juntos / mayor;
      final double desde = (math.min(x.a, x.b) + 0.5) * _alto;
      final double hasta = (math.max(x.a, x.b) + 0.5) * _alto;
      // La curva llega a tres cuartos de sus puntos de control.
      final double fuera =
          (size.width - 2) / 0.75 * math.sqrt((x.b - x.a).abs() / lejos);
      canvas.drawPath(
        Path()
          ..moveTo(0, desde)
          ..cubicTo(fuera, desde, fuera, hasta, 0, hasta),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 + peso * 2.5
          ..color = color.withValues(alpha: 0.25 + peso * 0.6),
      );
    }
    for (final int fila in <int>{
      for (final Cruce x in cruces) ...<int>[x.a, x.b],
    }) {
      canvas.drawCircle(
        Offset(2, (fila + 0.5) * _alto),
        2.5,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_Lineas v) => v.cruces != cruces || v.color != color;
}
