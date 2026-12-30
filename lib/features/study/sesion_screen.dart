import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';
import '../../core/utils/ids.dart';
import '../../data/db/database.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/app_icons.dart';
import '../library/application/biblioteca.dart';
import '../sync/application/sync_controller.dart';
import '../sync/data/sync_repository.dart' show recalcularTarjeta;
import 'piezas.dart';
import 'practica.dart';

/// Una sesión de repaso, a pantalla completa y sin nada más alrededor.
class SesionScreen extends ConsumerStatefulWidget {
  const SesionScreen({super.key});

  @override
  ConsumerState<SesionScreen> createState() => _SesionScreenState();
}

class _SesionScreenState extends ConsumerState<SesionScreen> {
  SesionDeRepaso? _sesion;
  bool _descubierta = false;
  int? _elegida;
  bool _guardando = false;
  bool _fallo = false;

  void _empezar() => setState(() {
    _sesion = SesionDeRepaso.empezar(
      ref.read(pendientesProvider).take(kPorSesion).toList(),
    );
    _descubierta = false;
    _elegida = null;
  });

  Future<void> _calificar(String nota) async {
    final SesionDeRepaso? s = _sesion;
    final Turno? t = s?.turno;
    if (s == null || t == null || _guardando) return;
    setState(() {
      _guardando = true;
      _fallo = false;
    });
    try {
      if (!t.repite) {
        final AppDatabase db = ref.read(databaseProvider);
        await db.repasar(nuevoId(), t.tarjeta, nota);
        await recalcularTarjeta(db, t.tarjeta.id);
      }
      if (!mounted) return;
      final SesionDeRepaso siguiente = s.responder(nota);
      setState(() {
        _sesion = siguiente;
        _descubierta = false;
        _elegida = null;
      });
      // Una vez, al acabar: el PC no necesita enterarse tarjeta a tarjeta.
      if (siguiente.cola.isEmpty) _sincronizar();
    } catch (_) {
      if (mounted) setState(() => _fallo = true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  void _sincronizar() =>
      unawaited(ref.read(syncProvider.notifier).sincronizar());

  @override
  Widget build(BuildContext context) {
    // Abierta directamente, la base puede tardar un momento en contestar.
    if (_sesion == null && ref.watch(tarjetasProvider).hasValue) {
      _sesion = SesionDeRepaso.empezar(
        ref.read(pendientesProvider).take(kPorSesion).toList(),
      );
    }
    final SesionDeRepaso? s = _sesion;
    final Turno? t = s?.turno;
    return PopScope<Object?>(
      onPopInvokedWithResult: (bool salio, _) {
        // Dejarla a medias también sube lo ya respondido.
        if (salio && (s?.respondidas ?? 0) > 0 && t != null) _sincronizar();
      },
      child: MarcoDePractica(
        titulo: tr('Repaso'),
        cuenta: s == null || t == null || t.repite
            ? ''
            : tr('{i} de {n}', <String, Object?>{
                'i': s.respondidas + 1,
                'n': s.total,
              }),
        avance: s == null || s.total == 0 ? 0 : s.respondidas / s.total,
        pie: t == null ? null : _pie(context.nb, t.tarjeta),
        child: s == null
            ? const SizedBox.shrink()
            : t == null
            ? _fin(s)
            : _tarjeta(context.nb, t),
      ),
    );
  }

  Widget _tarjeta(NbColors c, Turno turno) {
    final Tarjeta t = turno.tarjeta;
    final ({List<String> opciones, int correcta})? o = opcionesDe(t);
    final Edicion? libro =
        (ref.watch(edicionesProvider).value ?? const <Edicion>[])
            .where((Edicion e) => e.id == t.edicion)
            .firstOrNull;
    return SingleChildScrollView(
      key: ValueKey<String>('${t.id}${turno.repite}'),
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (libro != null)
            Text(
              libro.titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: c.text3),
            ),
          if (turno.repite)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tr('Vuelve a salir porque antes no la recordaste'),
                style: TextStyle(fontSize: 13, color: c.accent),
              ),
            ),
          const SizedBox(height: 14),
          Text(
            t.anverso,
            style: TextStyle(
              fontFamily: NbFonts.display,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 1.35,
              color: c.text,
            ),
          ),
          const SizedBox(height: 20),
          if (o != null)
            OpcionesDePregunta(
              opciones: o.opciones,
              elegida: _elegida,
              correcta: _descubierta ? o.correcta : null,
              alElegir: (int i) => setState(() {
                _elegida = i;
                _descubierta = true;
              }),
            ),
          if (_descubierta) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (o != null)
                    Text(
                      _elegida == o.correcta
                          ? tr('Eso es.')
                          : tr('Era la que está marcada.'),
                      style: TextStyle(
                        fontFamily: NbFonts.ui,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                  if (t.reverso.trim().isNotEmpty) ...<Widget>[
                    if (o != null)
                      const SizedBox(height: 8)
                    else ...<Widget>[
                      Divider(color: c.line2),
                      const SizedBox(height: 14),
                    ],
                    Text(
                      t.reverso,
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.5,
                        color: c.text,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (t.locator != null && libro?.ruta != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextButton.icon(
                  onPressed: () => context.push(
                    '/leer/${libro!.id}',
                    extra: jsonDecode(t.locator!) as Map<String, dynamic>,
                  ),
                  icon: const Icon(AppIcons.read, size: 18),
                  label: Text(tr('Ver en el libro')),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _pie(NbColors c, Tarjeta t) {
    if (!_descubierta) {
      return opcionesDe(t) != null
          ? const SizedBox.shrink()
          : FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () => setState(() => _descubierta = true),
              child: Text(tr('Ver la respuesta')),
            );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          _fallo
              ? tr('No se pudo guardar tu respuesta. Prueba otra vez.')
              : tr('¿Cuánto te costó recordarla?'),
          style: TextStyle(fontSize: 13, color: _fallo ? c.text : c.text2),
        ),
        const SizedBox(height: 10),
        Row(
          spacing: 8,
          children: <Widget>[
            for (final (String clave, String texto) in <(String, String)>[
              ('again', tr('Otra vez')),
              ('hard', tr('Difícil')),
              ('good', tr('Bien')),
              ('easy', tr('Fácil')),
            ])
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    backgroundColor: clave == 'good' ? c.accent : null,
                    foregroundColor: clave == 'good' ? c.ink : c.text,
                    side: BorderSide(
                      color: clave == 'good' ? c.accent : c.line2,
                    ),
                  ),
                  onPressed: _guardando ? null : () => _calificar(clave),
                  child: FittedBox(child: Text(texto, maxLines: 1)),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _fin(SesionDeRepaso s) {
    final int quedan = ref.watch(pendientesProvider).length;
    final bool hayRetos = ref.watch(retosProvider).value?.isNotEmpty ?? false;
    void volver() => Navigator.of(context).maybePop();
    return FinDePractica(
      titulo: s.total == 0 ? tr('Al día') : tr('Repaso terminado'),
      texto: s.total == 0
          ? tr(
              'No hay nada que repasar ahora. Lo que ya sabes vuelve cuando toca.',
            )
          : s.total == 1
          ? tr('Repasaste una tarjeta.')
          : tr(
              'Repasaste {n} tarjetas y recordaste {bien} a la primera.',
              <String, Object?>{'n': s.respondidas, 'bien': s.recordadas},
            ),
      acciones: <Widget>[
        if (quedan > 0) ...<Widget>[
          FilledButton(
            onPressed: _empezar,
            child: Text(
              tr('Repasar {n} más', <String, Object?>{
                'n': quedan > kPorSesion ? kPorSesion : quedan,
              }),
            ),
          ),
          OutlinedButton(onPressed: volver, child: Text(tr('Volver a Hoy'))),
        ] else ...<Widget>[
          FilledButton(onPressed: volver, child: Text(tr('Volver a Hoy'))),
          if (hayRetos)
            OutlinedButton(
              onPressed: () => context.pushReplacement('/retos'),
              child: Text(tr('Practicar')),
            ),
        ],
      ],
    );
  }
}
