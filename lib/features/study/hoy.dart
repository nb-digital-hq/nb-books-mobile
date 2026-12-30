import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/i18n.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_estilo.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/app_icons.dart';
import 'piezas.dart';
import 'practica.dart';
import 'tarjeta_editor.dart';

/// Lo de hoy: qué toca repasar, los retos y lo que se lleva andado.
class HoyEnEstudio extends ConsumerWidget {
  const HoyEnEstudio({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Hasta que la base conteste no se dice que no hay tarjetas.
    if (!ref.watch(tarjetasProvider).hasValue) return const SizedBox.shrink();
    final Progreso p = ref.watch(progresoProvider);
    return ListView(
      primary: true,
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      children: <Widget>[
        _Toca(tocan: ref.watch(pendientesProvider).length, total: p.total),
        const _Retos(),
        if (p.total > 0) ...<Widget>[
          CajaDeEstudio(titulo: tr('Lo que llevas'), child: _Reparto(p)),
          CajaDeEstudio(
            titulo: tr('Repasos de las últimas cuatro semanas'),
            detalle: p.repasos == 0
                ? tr('Aquí se verán tus repasos, día a día.')
                : p.repasos == 1
                ? (p.recordados == 1
                      ? tr('Un repaso, y lo recordaste.')
                      : tr('Un repaso; esa volverá pronto.'))
                : tr('{n} repasos; recordaste el {p} %.', <String, Object?>{
                    'n': p.repasos,
                    'p': (p.recordados / p.repasos * 100).round(),
                  }),
            child: _Mes(p.dias),
          ),
          CajaDeEstudio(
            titulo: tr('Lo que viene'),
            detalle: tr('Las tarjetas que tocan cada día de esta semana.'),
            child: _Semana(p.porVenir),
          ),
        ],
      ],
    );
  }
}

class _Toca extends StatelessWidget {
  const _Toca({required this.tocan, required this.total});
  final int tocan;
  final int total;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final int minutos = minutosDeRepaso(tocan);
    final (String titulo, String texto) = switch ((total, tocan)) {
      (0, _) => (
        tr('Todavía no tienes tarjetas'),
        tr(
          'Escribe la primera, o hazla de una frase mientras lees. Las de NB Books en el PC también llegan aquí.',
        ),
      ),
      (_, 0) => (
        tr('Al día'),
        tr(
          'No hay nada que repasar ahora. Lo que ya sabes vuelve cuando toca.',
        ),
      ),
      _ => (
        tocan == 1
            ? tr('Una tarjeta para repasar')
            : tr('{n} tarjetas para repasar', <String, Object?>{'n': tocan}),
        minutos == 1
            ? tr('Cosa de un minuto.')
            : tr('Unos {n} minutos.', <String, Object?>{'n': minutos}),
      ),
    };
    final Widget nueva = Text(tr('Nueva tarjeta'));
    void crear() => editarTarjeta(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.soft,
        borderRadius: BorderRadius.circular(context.estilo.radioTarjeta),
        border: Border.all(color: c.line2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            tr('Hoy'),
            style: TextStyle(
              fontFamily: NbFonts.ui,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: c.accent,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            titulo,
            style: TextStyle(
              fontFamily: NbFonts.display,
              fontSize: 23,
              fontWeight: FontWeight.w800,
              height: 1.2,
              color: c.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(texto, style: TextStyle(color: c.text2, height: 1.4)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              if (tocan > 0)
                FilledButton(
                  onPressed: () => context.push('/repaso'),
                  child: Text(tr('Empezar')),
                ),
              if (total == 0)
                FilledButton.icon(
                  onPressed: crear,
                  icon: const Icon(AppIcons.plus, size: 18),
                  label: nueva,
                )
              else
                OutlinedButton.icon(
                  onPressed: crear,
                  icon: const Icon(AppIcons.plus, size: 18),
                  label: nueva,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Retos extends ConsumerWidget {
  const _Retos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final NbColors c = context.nb;
    final bool hay = ref.watch(retosProvider).value?.isNotEmpty ?? false;
    return CajaDeEstudio(
      child: Row(
        children: <Widget>[
          Icon(AppIcons.challenge, color: c.accent, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tr('Retos'),
                  style: TextStyle(
                    fontFamily: NbFonts.ui,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hay
                      ? tr(
                          'Preguntas rápidas con lo que has marcado y buscado al leer.',
                        )
                      : tr(
                          'Aparecen cuando hayas resaltado frases en unos cuantos libros.',
                        ),
                  style: TextStyle(fontSize: 13, color: c.text2, height: 1.4),
                ),
              ],
            ),
          ),
          if (hay) ...<Widget>[
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: () => context.push('/retos'),
              child: Text(tr('Practicar')),
            ),
          ],
        ],
      ),
    );
  }
}

class _Reparto extends StatelessWidget {
  const _Reparto(this.p);
  final Progreso p;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final List<(String, int, Color)> partes = <(String, int, Color)>[
      (tr('Ya las sabes'), p.sabidas, c.accent),
      (tr('Aprendiendo'), p.aprendiendo, c.accent.withValues(alpha: 0.5)),
      (tr('Sin empezar'), p.nuevas, c.line2),
    ];
    return Column(
      children: <Widget>[
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: Row(
                spacing: 2,
                children: <Widget>[
                  for (final (_, int n, Color color) in partes)
                    if (n > 0)
                      Expanded(
                        flex: n,
                        child: ColoredBox(
                          color: color,
                          child: const SizedBox.expand(),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final (String nombre, int n, Color color) in partes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(nombre, style: TextStyle(color: c.text2)),
                ),
                Text(
                  '$n',
                  style: TextStyle(
                    fontFamily: NbFonts.ui,
                    fontWeight: FontWeight.w800,
                    color: c.text,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Mes extends StatelessWidget {
  const _Mes(this.dias);
  final List<DiaDeRepasos> dias;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final MaterialLocalizations l = MaterialLocalizations.of(context);
    final int maximo = dias.fold<int>(
      1,
      (int m, DiaDeRepasos d) => d.repasos > m ? d.repasos : m,
    );
    final TextStyle eje = TextStyle(fontSize: 11.5, color: c.text3);
    return Column(
      children: <Widget>[
        SizedBox(
          height: 72,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (final (int i, DiaDeRepasos d) in dias.indexed)
                Expanded(
                  child: Tooltip(
                    triggerMode: TooltipTriggerMode.tap,
                    message: tr('{dia}: {n} repasos', <String, Object?>{
                      'dia': l.formatFullDate(d.dia),
                      'n': d.repasos,
                    }),
                    child: Container(
                      alignment: Alignment.bottomCenter,
                      color: Colors.transparent,
                      padding: const EdgeInsets.symmetric(horizontal: 1.5),
                      child: Container(
                        height: d.repasos == 0
                            ? 3
                            : 6 + 66 * d.repasos / maximo,
                        decoration: BoxDecoration(
                          color: d.repasos == 0
                              ? c.line
                              : i == dias.length - 1
                              ? c.accent
                              : c.accent.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(l.formatShortMonthDay(dias.first.dia), style: eje),
            Text(tr('Hoy'), style: eje),
          ],
        ),
      ],
    );
  }
}

class _Semana extends StatelessWidget {
  const _Semana(this.dias);
  final List<DiaPorVenir> dias;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final MaterialLocalizations l = MaterialLocalizations.of(context);
    final int maximo = dias.fold<int>(
      1,
      (int m, DiaPorVenir d) => d.tarjetas > m ? d.tarjetas : m,
    );
    return Column(
      children: <Widget>[
        for (final (int i, DiaPorVenir d) in dias.indexed)
          Semantics(
            label: tr('{dia}: {n} tarjetas', <String, Object?>{
              'dia': l.formatFullDate(d.dia),
              'n': d.tarjetas,
            }),
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 64,
                    child: Text(
                      i == 0 ? tr('Hoy') : l.formatShortMonthDay(d.dia),
                      maxLines: 1,
                      style: TextStyle(fontSize: 12.5, color: c.text2),
                    ),
                  ),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: d.tarjetas / maximo,
                      minHeight: 8,
                      color: c.accent,
                      backgroundColor: c.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${d.tarjetas}',
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontFamily: NbFonts.ui,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
