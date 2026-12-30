import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';
import '../../core/i18n/idioma_controller.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_estilo.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/theme/theme_controller.dart';
import '../../shared/widgets/app_icons.dart';
import '../../shared/widgets/sheet.dart';
import '../../shared/widgets/sub_header.dart';
import '../../core/plataforma.dart';
import '../library/application/biblioteca.dart';
import '../library/application/fotos_de_autores.dart';
import '../narrador/ajustes_de_voz.dart';
import '../reader/presentation/ajustes_de_lectura_sheet.dart';
import '../suite/musica_de_lectura.dart';
import '../suite/suite_hub.dart';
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
              icono: AppIcons.layout,
              titulo: tr('Lenguaje de diseño'),
              subtitulo: nombreLenguaje(ref.watch(lenguajeProvider)),
              alPulsar: () => _elegirLenguaje(context, ref),
            ),
            FilaAjuste(
              icono: AppIcons.globe,
              titulo: tr('Idioma'),
              subtitulo: nombreDelIdioma(ref.watch(idiomaControllerProvider)),
              alPulsar: () => _elegirIdioma(context, ref),
            ),
            if (esAndroid)
              FilaAjuste(
                icono: AppIcons.image,
                titulo: tr('Ícono de la app'),
                subtitulo: tr(
                  'El color con que la ves en tu pantalla de inicio',
                ),
                alPulsar: () => context.push('/icono'),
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
            FilaAjuste(
              icono: AppIcons.narrator,
              titulo: tr('Voz y narrador'),
              subtitulo: tr('Óyelas y elige quién te lee en voz alta'),
              alPulsar: () => ajustarVoz(context),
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
            // Sin NB Hub Mobile la fila informa y no se puede pulsar.
            if (ref.watch(nbHubInstaladoProvider).value ?? false)
              FilaAjuste(
                icono: AppIcons.hub,
                titulo: tr('NB Hub Mobile'),
                subtitulo: tr(
                  'Vincula el teléfono una sola vez con el código QR de NB Hub y vale para toda la suite.',
                ),
                alPulsar: () => ref.read(nbHubMobileProvider).abrir(),
              )
            else
              FilaAjuste(
                icono: AppIcons.hub,
                titulo: tr('NB Hub Mobile'),
                subtitulo: tr(
                  'No está en este teléfono. NB Books funciona igual: se empareja directamente con NB Books en el PC.',
                ),
              ),
            const _MusicaDeLectura(),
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
              icono: AppIcons.lock,
              titulo: tr('Qué sale de este teléfono'),
              subtitulo: tr('A dónde va, cuándo y qué no sale nunca'),
              alPulsar: () => context.push('/privacidad'),
            ),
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
            FilaAjuste(
              icono: AppIcons.save,
              titulo: tr('Copias de seguridad'),
              subtitulo: tr('Guarda tus notas y tu avance, o recupéralos'),
              alPulsar: () => context.push('/copias'),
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

/// Música de lectura con NB Sound Mobile: opcional, apagada de fábrica y deshabilitada
/// con explicación si NB Sound Mobile no está o no deja a las apps de la suite.
class _MusicaDeLectura extends ConsumerWidget {
  const _MusicaDeLectura();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool instalado = ref.watch(nbSoundInstaladoProvider).value ?? false;
    final bool activa = ref.watch(musicaDeLecturaProvider).value ?? false;
    Future<void> fijar(bool v) async {
      await ref
          .read(databaseProvider)
          .fijarAjuste(kMusicaDeLectura, v ? '1' : '0');
      ref.invalidate(listasNbSoundProvider);
    }

    if (!instalado) {
      return FilaAjuste(
        icono: AppIcons.sound,
        titulo: tr('Música de lectura'),
        subtitulo: tr(
          'NB Sound Mobile no está en este teléfono. Instálalo para elegir una lista mientras lees.',
        ),
      );
    }
    final List<Widget> filas = <Widget>[
      FilaAjuste(
        icono: AppIcons.sound,
        titulo: tr('Música de lectura'),
        subtitulo: tr(
          'Elige una lista de NB Sound Mobile para leer con música. Nada sale del teléfono.',
        ),
        alPulsar: () => fijar(!activa),
        final_: Switch(value: activa, onChanged: fijar),
      ),
    ];
    if (activa) {
      final ListasNbSound? r = ref.watch(listasNbSoundProvider).value;
      if (r == null) {
        filas.add(
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          ),
        );
      } else if (r.motivo != null) {
        filas.add(
          _Nota(switch (r.motivo!) {
            MotivoSinMusica.appsApagadas => tr(
              'NB Sound Mobile no comparte sus listas: activa «Apps de la suite» en sus ajustes.',
            ),
            MotivoSinMusica.sinPermiso => tr(
              'NB Sound Mobile no reconoce esta instalación de NB Books: ambas deben venir de la misma fuente oficial.',
            ),
            MotivoSinMusica.sinApp => tr(
              'NB Sound Mobile no está en este teléfono. Instálalo para elegir una lista mientras lees.',
            ),
            MotivoSinMusica.fallo => tr(
              'No se pudieron leer las listas de NB Sound Mobile.',
            ),
          }),
        );
      } else if (r.listas.isEmpty) {
        filas.add(_Nota(tr('NB Sound Mobile todavía no tiene listas.')));
      } else {
        for (final ListaNbSound l in r.listas) {
          filas.add(
            FilaAjuste(
              icono: AppIcons.playlist,
              titulo: l.nombre,
              subtitulo: tr(
                '{n} canciones · tocar para reproducir',
                <String, Object?>{'n': l.canciones},
              ),
              alPulsar: () async {
                final bool ok = await ref
                    .read(nbSoundMobileProvider)
                    .reproducir(l.id);
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        tr(
                          'No se pudieron leer las listas de NB Sound Mobile.',
                        ),
                      ),
                    ),
                  );
                }
              },
            ),
          );
        }
      }
    }
    return Column(mainAxisSize: MainAxisSize.min, children: filas);
  }
}

/// Estado de la música de lectura bajo su interruptor: alineado con el texto de
/// las filas y con el tono de un subtítulo.
class _Nota extends StatelessWidget {
  const _Nota(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(56, 0, 18, 10),
    child: Text(
      texto,
      style: TextStyle(
        fontFamily: NbFonts.ui,
        fontSize: 12.5,
        color: context.nb.text3,
      ),
    ),
  );
}

/// Nombre neutro de cada lenguaje (igual que en el escritorio).
String nombreLenguaje(NbLenguaje l) => switch (l) {
  NbLenguaje.tonal => tr('Tonal'),
  NbLenguaje.suave => tr('Suave'),
  NbLenguaje.nitido => tr('Nítido'),
};

String _descripcionLenguaje(NbLenguaje l) => switch (l) {
  NbLenguaje.tonal => tr('Píldoras, lienzo flotante y superficies tonales.'),
  NbLenguaje.suave => tr('Cápsulas suaves y tarjetas agrupadas.'),
  NbLenguaje.nitido => tr('Fondo continuo, trazos rectos y barra de acento.'),
};

/// Cambia la forma de la app sin tocar los colores del tema; se aplica y se
/// guarda al instante, sin botón «Guardar».
Future<void> _elegirLenguaje(BuildContext context, WidgetRef ref) async {
  final NbLenguaje actual = ref.read(lenguajeProvider);
  final NbLenguaje? elegido = await mostrarHojaMenu<NbLenguaje>(
    context,
    builder: (BuildContext ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final NbLenguaje l in NbLenguaje.values)
          ListTile(
            title: Text(nombreLenguaje(l)),
            subtitle: Text(_descripcionLenguaje(l)),
            trailing: l == actual ? const Icon(AppIcons.check) : null,
            onTap: () => Navigator.of(ctx).pop(l),
          ),
      ],
    ),
  );
  if (elegido != null && elegido != actual) {
    ref.read(lenguajeProvider.notifier).elegir(elegido);
  }
}
