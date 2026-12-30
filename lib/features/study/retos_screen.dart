import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/app_icons.dart';
import 'piezas.dart';
import 'practica.dart';

/// Una tanda de retos. No se apuntan aciertos ni fallos, y no tocan el repaso.
class RetosScreen extends ConsumerStatefulWidget {
  const RetosScreen({super.key});

  @override
  ConsumerState<RetosScreen> createState() => _RetosScreenState();
}

class _RetosScreenState extends ConsumerState<RetosScreen> {
  List<Reto>? _retos;
  int _i = 0;
  int? _elegida;
  int _bien = 0;
  bool _fallo = false;

  @override
  void initState() {
    super.initState();
    _retos = ref.read(retosProvider).value;
    if (_retos == null) _otraTanda();
  }

  Future<void> _otraTanda() async {
    try {
      final List<Reto> nuevos = await pedirRetos(ref.read(databaseProvider));
      if (!mounted) return;
      setState(() {
        _retos = nuevos;
        _i = 0;
        _bien = 0;
        _elegida = null;
        _fallo = false;
      });
    } catch (_) {
      if (mounted) setState(() => _fallo = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final List<Reto>? retos = _retos;
    final Reto? r = retos == null || _i >= retos.length ? null : retos[_i];
    return MarcoDePractica(
      titulo: tr('Retos'),
      cuenta: r == null
          ? ''
          : tr('{i} de {n}', <String, Object?>{
              'i': _i + 1,
              'n': retos!.length,
            }),
      avance: retos == null || retos.isEmpty ? 0 : _i / retos.length,
      pie: r == null || _elegida == null
          ? null
          : FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () => setState(() {
                _elegida = null;
                _i++;
              }),
              child: Text(tr('Siguiente')),
            ),
      child: r != null
          ? _reto(c, r)
          : retos == null && !_fallo
          ? const SizedBox.shrink()
          : FinDePractica(
              titulo: retos == null || retos.isEmpty
                  ? tr('Retos')
                  : tr('Hasta aquí esta tanda'),
              texto: _fallo
                  ? tr('No se pudieron preparar los retos.')
                  : retos == null || retos.isEmpty
                  ? tr(
                      'Aparecen cuando hayas resaltado frases en unos cuantos libros.',
                    )
                  : tr('Reconociste {bien} de {n}.', <String, Object?>{
                      'bien': _bien,
                      'n': retos.length,
                    }),
              acciones: <Widget>[
                if (_fallo || (retos?.isNotEmpty ?? false))
                  FilledButton(
                    onPressed: _otraTanda,
                    child: Text(tr('Otra tanda')),
                  ),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: Text(tr('Volver a Hoy')),
                ),
              ],
            ),
    );
  }

  Widget _reto(NbColors c, Reto r) => SingleChildScrollView(
    key: ValueKey<int>(_i),
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          switch (r.clase) {
            'completar' => tr('¿Qué palabra falta?'),
            'libro' => tr('¿De qué libro es?'),
            _ => tr('¿Qué significa aquí «{palabra}»?', <String, Object?>{
              'palabra': r.termino ?? '',
            }),
          },
          style: TextStyle(
            fontFamily: NbFonts.display,
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: c.text,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.only(left: 14),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: c.accent, width: 3)),
          ),
          child: Text(
            r.texto,
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 17,
              height: 1.5,
              color: c.text,
            ),
          ),
        ),
        const SizedBox(height: 20),
        OpcionesDePregunta(
          opciones: r.opciones,
          elegida: _elegida,
          correcta: _elegida == null ? null : r.correcta,
          alElegir: (int i) => setState(() {
            _elegida = i;
            if (i == r.correcta) _bien++;
          }),
        ),
        if (_elegida != null) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              _elegida == r.correcta
                  ? tr('Eso es.')
                  : tr('Era la que está marcada.'),
              style: TextStyle(
                fontFamily: NbFonts.ui,
                fontWeight: FontWeight.w800,
                color: c.text,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(r.titulo, style: TextStyle(color: c.text2)),
          if (r.edicion != null && r.locator != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: () =>
                    context.push('/leer/${r.edicion}', extra: r.locator),
                icon: const Icon(AppIcons.read, size: 18),
                label: Text(tr('Ver en el libro')),
              ),
            ),
        ],
      ],
    ),
  );
}
