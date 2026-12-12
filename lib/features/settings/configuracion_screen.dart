import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';
import '../../core/i18n/idioma_controller.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/theme/theme_controller.dart';
import '../../shared/widgets/app_icons.dart';
import '../../shared/widgets/sheet.dart';
import '../../shared/widgets/sub_header.dart';
import '../../core/plataforma.dart';
import '../library/application/biblioteca.dart';
import '../library/application/fotos_de_autores.dart';
import '../reader/presentation/ajustes_de_lectura_sheet.dart';
import '../sync/application/sync_controller.dart';
import 'ajustes_comunes.dart';

/// Configuración: cómo se ve la app, cómo se leen los libros, qué se enseña, la
/// categoría fija NB Hub (continuidad con el PC), el espacio y Acerca de. Los datos
/// personales no están aquí: viven en Perfil.
class ConfiguracionScreen extends ConsumerWidget {
  const ConfiguracionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final NbColors c = context.nb;
    final bool ocultar = ref.watch(ocultarTelefonoProvider).value ?? false;
    final bool fotos = ref.watch(fotosDeAutoresActivasProvider).value ?? false;
    final EstadoSync sync = ref.watch(syncProvider);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: <Widget>[
            SubHeader(title: tr('Configuración')),
            EtiquetaDeSeccion(tr('Apariencia')),
            FilaAjuste(
              icono: AppIcons.palette,
              titulo: tr('Temas'),
              subtitulo: nbThemeByKey(ref.watch(themeControllerProvider)).label,
              alPulsar: () => context.push('/temas'),
            ),
            FilaAjuste(
              icono: AppIcons.globe,
              titulo: tr('Idioma'),
              subtitulo: nombreDelIdioma(ref.watch(idiomaControllerProvider)),
              alPulsar: () => _elegirIdioma(context, ref),
            ),
            EtiquetaDeSeccion(tr('Lectura')),
            FilaAjuste(
              icono: AppIcons.typography,
              titulo: tr('Ajustes de lectura'),
              subtitulo: tr(
                'Letra, márgenes, fondo y cómo se pasan las páginas',
              ),
              alPulsar: () => mostrarAjustesDeLectura(context),
            ),
            EtiquetaDeSeccion(tr('Biblioteca')),
            FilaAjuste(
              icono: AppIcons.hide,
              titulo: tr('Ocultar los libros del teléfono'),
              subtitulo: tr('Solo se ven los que llegan del PC.'),
              alPulsar: () => _ocultar(ref, !ocultar),
              final_: Switch(
                value: ocultar,
                onChanged: (bool v) => _ocultar(ref, v),
              ),
            ),
            const EtiquetaDeSeccion('NB Hub'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Text(tr('Sin vínculo con NB Hub')),
            ),
            FilaAjuste(
              icono: AppIcons.laptop,
              titulo: tr('NB Books en el PC'),
              subtitulo: sync.pc == null
                  ? tr('Emparejar, elegir libros y sincronizar')
                  : tr('{pc} · elegir libros y sincronizar', <String, Object?>{
                      'pc': sync.pc!.nombre,
                    }),
              alPulsar: () =>
                  context.push(sync.pc == null ? '/emparejar' : '/pc'),
            ),
            if (sync.pc != null)
              FilaAjuste(
                icono: AppIcons.remote,
                titulo: tr('Leer en el PC'),
                subtitulo: tr('El teléfono como mando del lector del PC'),
                alPulsar: () => context.push('/mando'),
              ),
            EtiquetaDeSeccion(tr('Privacidad')),
            FilaAjuste(
              icono: AppIcons.author,
              titulo: tr('Fotos de autores'),
              subtitulo: tr(
                'Se envía el nombre de cada autor al servicio de fotos. Las imágenes se guardan en el teléfono.',
              ),
              alPulsar: () => _fotos(ref, !fotos),
              final_: Switch(
                value: fotos,
                onChanged: (bool v) => _fotos(ref, v),
              ),
            ),
            EtiquetaDeSeccion(tr('Almacenamiento')),
            FilaAjuste(
              icono: AppIcons.storage,
              titulo: tr('Descargas y espacio'),
              subtitulo: tr('Lo que ocupa cada libro y la caché de lectura'),
              alPulsar: () => context.push('/almacenamiento'),
            ),
            EtiquetaDeSeccion(tr('Acerca de')),
            FilaAjuste(
              icono: AppIcons.info,
              titulo: tr('Acerca de'),
              subtitulo: actualizadorDirecto
                  ? tr('Versión y actualizaciones')
                  : tr('Versión y código fuente'),
              alPulsar: () => context.push('/acerca'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _ocultar(WidgetRef ref, bool v) =>
      ref.read(databaseProvider).fijarAjuste(kOcultarTelefono, v ? '1' : '0');

  Future<void> _fotos(WidgetRef ref, bool v) =>
      ref.read(fotosDeAutoresProvider.notifier).activar(v);
}

/// El nombre de cada idioma en su propio idioma, para que quien no entiende el
/// actual reconozca el suyo.
String nombreDelIdioma(Idioma i) => switch (i) {
  Idioma.sistema => tr('El del sistema'),
  Idioma.es => 'Español',
  Idioma.en => 'English',
  Idioma.pt => 'Português',
};

Future<void> _elegirIdioma(BuildContext context, WidgetRef ref) async {
  final Idioma actual = ref.read(idiomaControllerProvider);
  final Idioma? elegido = await mostrarHojaMenu<Idioma>(
    context,
    builder: (BuildContext ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final Idioma i in Idioma.values)
          ListTile(
            title: Text(nombreDelIdioma(i)),
            trailing: i == actual ? const Icon(AppIcons.check) : null,
            onTap: () => Navigator.of(ctx).pop(i),
          ),
      ],
    ),
  );
  if (elegido != null && elegido != actual) {
    ref.read(idiomaControllerProvider.notifier).elegir(elegido);
  }
}
