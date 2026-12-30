import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';
import '../../core/utils/ids.dart';
import '../../data/db/database.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/widgets/chip_pill.dart';
import '../../shared/widgets/sub_header.dart';
import '../library/application/biblioteca.dart';
import '../sync/application/sync_controller.dart';
import 'practica.dart';

/// El pasaje del que se hace una tarjeta: su libro, su cita y dónde está.
typedef PasajeDeTarjeta = ({
  String edicion,
  String cita,
  Map<String, dynamic> locator,
});

/// Abre el editor para escribir una tarjeta, o para corregir [tarjeta].
Future<void> editarTarjeta(
  BuildContext context, {
  Tarjeta? tarjeta,
  PasajeDeTarjeta? pasaje,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => TarjetaEditor(tarjeta: tarjeta, pasaje: pasaje),
  ),
);

class TarjetaEditor extends ConsumerStatefulWidget {
  const TarjetaEditor({super.key, this.tarjeta, this.pasaje});
  final Tarjeta? tarjeta;
  final PasajeDeTarjeta? pasaje;

  @override
  ConsumerState<TarjetaEditor> createState() => _TarjetaEditorState();
}

class _TarjetaEditorState extends ConsumerState<TarjetaEditor> {
  final TextEditingController _pregunta = TextEditingController();
  final TextEditingController _respuesta = TextEditingController();
  final List<TextEditingController> _opciones = <TextEditingController>[
    for (int i = 0; i < 4; i++) TextEditingController(),
  ];
  final FocusNode _foco = FocusNode();
  bool _conOpciones = false;
  int _correcta = 0;
  String? _libro;
  FalloDeTarjeta? _falta;
  bool _guardando = false;

  String get _cita {
    final String s = widget.pasaje?.cita.trim() ?? '';
    return s.characters.take(kMaximoDeCampo).toString();
  }

  @override
  void initState() {
    super.initState();
    _libro = widget.pasaje?.edicion ?? widget.tarjeta?.edicion;
    _respuesta.text = _cita;
    final Tarjeta? t = widget.tarjeta;
    if (t == null) return;
    _pregunta.text = t.anverso;
    _respuesta.text = t.reverso;
    final ({List<String> opciones, int correcta})? o = opcionesDe(t);
    if (o == null) return;
    _conOpciones = true;
    _correcta = o.correcta;
    while (_opciones.length < o.opciones.length) {
      _opciones.add(TextEditingController());
    }
    for (final (int i, String texto) in o.opciones.indexed) {
      _opciones[i].text = texto;
    }
  }

  @override
  void dispose() {
    _pregunta.dispose();
    _respuesta.dispose();
    for (final TextEditingController o in _opciones) {
      o.dispose();
    }
    _foco.dispose();
    super.dispose();
  }

  Future<void> _guardar(String libro, {bool otra = false}) async {
    final List<String> opciones = <String>[
      for (final TextEditingController o in _opciones) o.text,
    ];
    final FalloDeTarjeta? falta = revisarTarjeta(
      _pregunta.text,
      _respuesta.text,
      _conOpciones ? opciones : null,
      _correcta,
    );
    setState(() => _falta = falta);
    if (falta != null || _guardando) return;
    setState(() => _guardando = true);
    final List<String> llenas = <String>[
      for (final String o in opciones)
        if (o.trim().isNotEmpty) o.trim(),
    ];
    final ScaffoldMessengerState avisos = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(databaseProvider)
          .guardarTarjeta(
            id: widget.tarjeta?.id ?? nuevoId(),
            edicion: libro,
            anverso: _pregunta.text.trim(),
            reverso: _respuesta.text.trim(),
            opciones: _conOpciones
                ? jsonEncode(<String, Object?>{
                    'options': llenas,
                    'correct': llenas.indexOf(opciones[_correcta].trim()),
                  })
                : null,
            locator: widget.pasaje == null
                ? null
                : jsonEncode(widget.pasaje!.locator),
            anterior: widget.tarjeta,
          );
    } catch (_) {
      if (mounted) setState(() => _guardando = false);
      avisos.showSnackBar(
        SnackBar(content: Text(tr('No se pudo guardar la tarjeta.'))),
      );
      return;
    }
    if (!mounted) return;
    unawaited(ref.read(syncProvider.notifier).sincronizar());
    avisos.showSnackBar(SnackBar(content: Text(tr('Tarjeta guardada.'))));
    if (!otra) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _guardando = false;
      _pregunta.clear();
      _respuesta.text = _cita;
      for (final TextEditingController o in _opciones) {
        o.clear();
      }
      _correcta = 0;
    });
    _foco.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final List<Edicion> libros = _recientes();
    final String? libro = _libro ?? libros.firstOrNull?.id;
    final bool nueva = widget.tarjeta == null;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SubHeader(
              title: nueva ? tr('Nueva tarjeta') : tr('Editar la tarjeta'),
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: libro == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          tr(
                            'Añade un libro a tu biblioteca para poder hacerle tarjetas.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.text2, height: 1.4),
                        ),
                      ),
                    )
                  : _formulario(c, libros, libro, nueva),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formulario(
    NbColors c,
    List<Edicion> libros,
    String libro,
    bool nueva,
  ) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
    children: <Widget>[
      // Una tarjeta hecha de un pasaje, o ya guardada, es de su libro.
      if (nueva && widget.pasaje == null)
        DropdownButtonFormField<String>(
          initialValue: libro,
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('Libro')),
          items: <DropdownMenuItem<String>>[
            for (final Edicion e in libros)
              DropdownMenuItem<String>(
                value: e.id,
                child: Text(e.titulo, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (String? v) => setState(() => _libro = v),
        )
      else
        Text(
          libros.where((Edicion e) => e.id == libro).firstOrNull?.titulo ?? '',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: c.text2),
        ),
      if (nueva) ...<Widget>[
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final (bool v, String texto) in <(bool, String)>[
              (false, tr('Pregunta y respuesta')),
              (true, tr('Con opciones')),
            ])
              ChipPill(
                label: texto,
                active: _conOpciones == v,
                onTap: () => setState(() {
                  _conOpciones = v;
                  _falta = null;
                }),
              ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      TextField(
        controller: _pregunta,
        focusNode: _foco,
        autofocus: nueva,
        minLines: 2,
        maxLines: 6,
        maxLength: kMaximoDeCampo,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: tr('Pregunta')),
      ),
      if (_conOpciones) ...<Widget>[
        const SizedBox(height: 8),
        Text(
          tr('Marca la correcta. La cuarta puede quedar vacía.'),
          style: TextStyle(fontSize: 13, color: c.text2),
        ),
        RadioGroup<int>(
          groupValue: _correcta,
          onChanged: (int? v) => setState(() => _correcta = v ?? 0),
          child: Column(
            children: <Widget>[
              for (final (int i, TextEditingController o) in _opciones.indexed)
                Row(
                  children: <Widget>[
                    Radio<int>(value: i),
                    Expanded(
                      child: TextField(
                        controller: o,
                        maxLength: kMaximoDeCampo,
                        decoration: InputDecoration(
                          labelText: tr('Opción {n}', <String, Object?>{
                            'n': i + 1,
                          }),
                          counterText: '',
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 12),
      TextField(
        controller: _respuesta,
        minLines: 3,
        maxLines: 8,
        maxLength: kMaximoDeCampo,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: _conOpciones
              ? tr('Explicación (opcional)')
              : tr('Respuesta'),
        ),
      ),
      if (_falta != null)
        Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(switch (_falta!) {
              FalloDeTarjeta.faltanCampos => tr(
                'Escribe la pregunta y la respuesta.',
              ),
              FalloDeTarjeta.faltanOpciones => tr(
                'Hacen falta al menos tres opciones distintas, y la correcta entre ellas.',
              ),
              FalloDeTarjeta.seContesta => tr(
                'La respuesta no puede ser igual que la pregunta.',
              ),
            }, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        ),
      const SizedBox(height: 4),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        onPressed: _guardando ? null : () => _guardar(libro),
        child: Text(tr('Guardar')),
      ),
      if (nueva) ...<Widget>[
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed: _guardando ? null : () => _guardar(libro, otra: true),
          child: Text(tr('Guardar y crear otra')),
        ),
      ],
    ],
  );

  /// Los leídos hace poco primero: una tarjeta se escribe sobre algo que se
  /// acaba de leer.
  List<Edicion> _recientes() {
    final List<Edicion> todas =
        ref.watch(edicionesProvider).value ?? const <Edicion>[];
    final List<Edicion> leidas = <Edicion>[
      for (final (Edicion e, _) in seguirLeyendo(
        todas,
        ref.watch(posicionesProvider).value ?? const <Posicion>[],
      ))
        e,
    ];
    final Set<String> ids = <String>{for (final Edicion e in leidas) e.id};
    return <Edicion>[
      ...leidas,
      for (final Edicion e in todas)
        if (!ids.contains(e.id)) e,
    ];
  }
}
