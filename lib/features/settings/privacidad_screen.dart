import 'package:material_ui/material_ui.dart';

import '../../core/i18n/i18n.dart';
import '../../core/plataforma.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/app_icons.dart';
import '../../shared/widgets/sub_header.dart';

/// "Privacidad": qué sale del teléfono, a dónde y cuándo, dicho para cualquiera. Tiene que
/// contar lo mismo que docs/audit/privacy.md.
class PrivacidadScreen extends StatelessWidget {
  const PrivacidadScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.nb.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: <Widget>[
            SubHeader(title: tr('Privacidad')),
            _Punto(
              icono: AppIcons.lock,
              titulo: tr('Nada sale sin que lo pidas'),
              texto: tr(
                'Sin cuentas, publicidad, estadísticas de uso ni informes de errores. Lo que lees y lo que anotas es tuyo.',
              ),
            ),
            _Punto(
              icono: AppIcons.laptop,
              titulo: tr('Solo con tu PC'),
              texto: tr(
                'Sincronizar, descargar y Leer en el PC hablan únicamente con el PC que emparejaste, por tu red y cifrado.',
              ),
            ),
            _Punto(
              icono: AppIcons.phone,
              titulo: tr('Los libros de tu teléfono no se envían'),
              texto: tr(
                'Los que añades aquí, y lo que lees y anotas en ellos, se quedan aquí.',
              ),
            ),
            _Punto(
              icono: AppIcons.author,
              titulo: tr('Fotos de autores, solo si las activas'),
              texto: tr(
                'Se pregunta por el nombre de cada autor en Wikidata y se baja su foto de Wikimedia Commons. Viene apagado.',
              ),
            ),
            _Punto(
              icono: AppIcons.hub,
              titulo: tr('Con las demás apps de NB Digital'),
              texto: tr(
                'NB Hub, NB SelfCare y NB Sound, si están en este teléfono, solo ven lo justo: el libro que lees, tus minutos del día y la música que pides. Nunca el texto ni tus notas.',
              ),
            ),
            if (esAndroid)
              _Punto(
                icono: AppIcons.layout,
                titulo: tr('Los widgets se ven sin abrir la app'),
                texto: tr(
                  'Enseñan el título y la portada de lo que lees o escuchas en tu pantalla de inicio, y solo si los pones.',
                ),
              ),
            if (actualizadorDirecto)
              _Punto(
                icono: AppIcons.refresh,
                titulo: tr('Actualizaciones, solo a petición'),
                texto: tr(
                  'Se busca una versión nueva en GitHub cuando tocas «Buscar actualizaciones» en Acerca de.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Punto extends StatelessWidget {
  const _Punto({
    required this.icono,
    required this.titulo,
    required this.texto,
  });

  final IconData icono;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icono, color: c.accent, size: 22),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    titulo,
                    style: TextStyle(
                      fontFamily: NbFonts.ui,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    texto,
                    style: TextStyle(
                      fontFamily: NbFonts.ui,
                      fontSize: 13.5,
                      height: 1.45,
                      color: c.text2,
                    ),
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
