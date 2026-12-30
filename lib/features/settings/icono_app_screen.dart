import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/i18n.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/app_icons.dart';
import '../../shared/widgets/aviso.dart';
import '../../shared/widgets/sub_header.dart';
import 'iconos_app.dart';

/// "Ícono de la app": el logotipo sobre el color que se elija. Se aplica al salir.
class IconoAppScreen extends ConsumerWidget {
  const IconoAppScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final NbColors c = context.nb;
    final String puesto = ref.watch(iconoDeLaAppProvider).value ?? '';
    final List<(String, String, Color)> todos = <(String, String, Color)>[
      ('', tr('El de siempre'), kDiscoDeFabrica),
      ...kIconosApp,
    ];
    // Con la letra grande, menos por fila: el nombre tiene que caber.
    final double lado = 92 * MediaQuery.textScalerOf(context).scale(1);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SubHeader(title: tr('Ícono de la app')),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                tr(
                  'Es el que verás en la pantalla de inicio. Cambia cuando sales de la app.',
                ),
                style: TextStyle(
                  fontFamily: NbFonts.ui,
                  fontSize: 13,
                  height: 1.4,
                  color: c.text2,
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints caja) =>
                    GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: math.max(
                          2,
                          (caja.maxWidth - 28) ~/ lado,
                        ),
                        mainAxisExtent:
                            74 + 38 * MediaQuery.textScalerOf(context).scale(1),
                      ),
                      itemCount: todos.length,
                      itemBuilder: (BuildContext context, int i) {
                        final (String clave, String nombre, Color color) =
                            todos[i];
                        return _Icono(
                          nombre: nombre,
                          color: color,
                          puesto: clave == puesto,
                          alPulsar: () async {
                            if (clave == puesto) return;
                            final bool bien = await ref
                                .read(iconoDeLaAppProvider.notifier)
                                .elegir(clave);
                            if (!context.mounted) return;
                            avisar(
                              context,
                              bien
                                  ? tr('Lo verás al salir de la app.')
                                  : tr('No se pudo cambiar el ícono.'),
                            );
                          },
                        );
                      },
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Icono extends StatelessWidget {
  const _Icono({
    required this.nombre,
    required this.color,
    required this.puesto,
    required this.alPulsar,
  });

  final String nombre;
  final Color color;
  final bool puesto;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    return Semantics(
      button: true,
      selected: puesto,
      label: nombre,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: alPulsar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(
            children: <Widget>[
              Container(
                width: 60,
                height: 60,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: puesto ? c.accent : c.bg.withValues(alpha: 0),
                    width: 2.5,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset('assets/images/logo_figura.png'),
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (puesto) ...<Widget>[
                      Icon(AppIcons.check, size: 14, color: c.accent),
                      const SizedBox(width: 2),
                    ],
                    Flexible(
                      child: Text(
                        nombre,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: NbFonts.ui,
                          fontSize: 11.5,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: puesto ? c.accent : c.text2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
