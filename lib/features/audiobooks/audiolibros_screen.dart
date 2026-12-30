import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/barra_raiz.dart';
import '../../core/i18n/i18n.dart';
import '../../data/db/database.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_estilo.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/app_icons.dart';
import '../../shared/widgets/aviso.dart';
import '../../shared/widgets/portada.dart';
import '../../shared/widgets/section_head.dart';
import '../library/application/biblioteca.dart';
import '../profile/perfil.dart' show bytesLegibles, duracionLegible;
import '../sync/application/sync_controller.dart';
import 'escucha.dart';

/// Pone a sonar uno descargado y abre la vista de escucha.
Future<void> escuchar(BuildContext context, WidgetRef ref, Audiolibro a) async {
  final bool pudo = await ref.read(escuchaProvider.notifier).abrir(a);
  if (!context.mounted) return;
  if (pudo) {
    unawaited(context.push('/escucha'));
  } else {
    avisar(
      context,
      tr('Este audiolibro no se deja reproducir. Descárgalo de nuevo.'),
    );
  }
}

Future<void> _descargar(
  BuildContext context,
  WidgetRef ref,
  Audiolibro a,
) async {
  final String? fallo = await ref
      .read(descargasDeAudioProvider.notifier)
      .descargar(a);
  if (fallo != null && context.mounted) {
    avisar(
      context,
      fallo == 'error_descarga'
          ? tr('No se pudo descargar el audiolibro.')
          : tr('No hay conexión con el PC.'),
    );
  }
}

/// Lo que falta, o lo que dura si no se ha empezado.
String _tiempo(Audiolibro a) {
  String de(int ms) => duracionLegible((ms / 60000).ceil());
  if (a.terminado) return tr('Terminado');
  return a.posicionMs > 0
      ? tr('Quedan {t}', <String, Object?>{
          't': de(a.duracionMs - a.posicionMs),
        })
      : de(a.duracionMs);
}

/// Audiolibros: lo que NB Books preparó de tus libros, para llevártelo.
class AudiolibrosScreen extends ConsumerWidget {
  const AudiolibrosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Audiolibro>? todos = ref.watch(audiolibrosProvider).value;
    final Map<String, Edicion> libros = <String, Edicion>{
      for (final Edicion e
          in ref.watch(edicionesProvider).value ?? const <Edicion>[])
        e.id: e,
    };
    if (todos == null) return const SizedBox.shrink();
    return RefreshIndicator(
      onRefresh: () => ref.read(syncProvider.notifier).sincronizar(),
      child: ListView(
        primary: true,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: <Widget>[
          BarraRaiz(titulo: tr('Audiolibros')),
          if (todos.isEmpty)
            const _Vacio()
          else ...<Widget>[
            const SeguirEscuchando(),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              child: SectionHead(title: tr('Todos tus audiolibros')),
            ),
            for (final Audiolibro a in todos)
              _Fila(audiolibro: a, libro: libros[a.edicion]),
          ],
        ],
      ),
    );
  }
}

class _Vacio extends ConsumerWidget {
  const _Vacio();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final NbColors c = context.nb;
    final bool conPc = ref.watch(
      syncProvider.select((EstadoSync s) => s.pc != null),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 56, 28, 0),
      child: Column(
        children: <Widget>[
          Icon(AppIcons.audiobooks, size: 44, color: c.accent),
          const SizedBox(height: 16),
          Text(
            tr('Aquí estarán tus libros leídos en voz alta'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: NbFonts.display,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.25,
              color: c.text,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            conPc
                ? tr(
                    'Prepara un audiolibro en NB Books, en el PC, de un libro que tengas elegido para este teléfono. Al sincronizar aparecerá aquí para descargarlo.',
                  )
                : tr(
                    'NB Books los prepara en el PC con una voz que vive en tu equipo. Conecta el PC y descárgalos para escucharlos donde quieras.',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.5, height: 1.45, color: c.text2),
          ),
          if (!conPc) ...<Widget>[
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => context.push('/emparejar'),
              child: Text(tr('Conectar el PC')),
            ),
          ],
        ],
      ),
    );
  }
}

/// Lo último que se dejó a medias. Nada si no hay, o si ya está en la barra: dos
/// sitios para lo mismo en una pantalla sobran.
class SeguirEscuchando extends ConsumerWidget {
  const SeguirEscuchando({super.key, this.titulo = false});

  /// Con su encabezado, para Inicio.
  final bool titulo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Audiolibro? a =
        (ref.watch(audiolibrosProvider).value ?? const <Audiolibro>[])
            .where(
              (Audiolibro a) =>
                  a.escuchadoEn != null && !a.terminado && a.posicionMs > 0,
            )
            .firstOrNull;
    final bool enLaBarra = ref.watch(
      escuchaProvider.select((Escucha? e) => e != null && e.libro.id == a?.id),
    );
    if (a == null || enLaBarra) return const SizedBox.shrink();
    final Edicion? libro =
        (ref.watch(edicionesProvider).value ?? const <Edicion>[])
            .where((Edicion e) => e.id == a.edicion)
            .firstOrNull;
    final Widget tarjeta = _Seguir(audiolibro: a, libro: libro);
    return titulo
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                child: SectionHead(title: tr('Seguir escuchando')),
              ),
              tarjeta,
            ],
          )
        : tarjeta;
  }
}

/// Lo último que se dejó a medias, con lo que falta.
class _Seguir extends ConsumerWidget {
  const _Seguir({required this.audiolibro, required this.libro});
  final Audiolibro audiolibro;
  final Edicion? libro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final NbColors c = context.nb;
    final Audiolibro a = audiolibro;
    final double? descarga = ref.watch(
      descargasDeAudioProvider.select((Map<String, double> m) => m[a.id]),
    );
    final bool aqui = a.ruta != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(context.estilo.radioTarjeta),
          border: Border.all(color: c.line),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[c.soft, c.bg2],
          ),
        ),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 92,
              child: Portada(
                titulo: libro?.titulo ?? a.titulo,
                autor: libro == null ? null : autoresDe(libro!),
                ruta: libro?.rutaPortada,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    libro?.titulo ?? a.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: NbFonts.display,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    a.entero ? _tiempo(a) : '${a.titulo} · ${_tiempo(a)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: c.text2),
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: (a.posicionMs / a.duracionMs).clamp(0.02, 1),
                    minHeight: 5,
                    color: c.accent,
                    backgroundColor: c.line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: descarga != null
                        ? null
                        : aqui
                        ? () => escuchar(context, ref, a)
                        : () => _descargar(context, ref, a),
                    icon: Icon(
                      aqui ? AppIcons.play : AppIcons.download,
                      size: 18,
                    ),
                    label: Text(
                      descarga != null
                          ? '${(descarga * 100).round()} %'
                          : aqui
                          ? tr('Continuar')
                          : tr('Descargar'),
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

class _Fila extends ConsumerWidget {
  const _Fila({required this.audiolibro, required this.libro});
  final Audiolibro audiolibro;
  final Edicion? libro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final NbColors c = context.nb;
    final Audiolibro a = audiolibro;
    final double? descarga = ref.watch(
      descargasDeAudioProvider.select((Map<String, double> m) => m[a.id]),
    );
    final bool aqui = a.ruta != null;
    final String titulo = libro?.titulo ?? a.titulo;
    return InkWell(
      onTap: descarga != null
          ? null
          : aqui
          ? () => escuchar(context, ref, a)
          : () => _descargar(context, ref, a),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 6, 8),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 48,
              child: Portada(
                titulo: titulo,
                ruta: libro?.rutaPortada,
                radio: 4,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: NbFonts.ui,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                    ),
                  ),
                  if (!a.entero)
                    Text(
                      a.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: c.text2),
                    ),
                  const SizedBox(height: 3),
                  Text(
                    <String>[
                      _tiempo(a),
                      if (a.parcial) tr('Preparado en parte'),
                      if (!aqui) bytesLegibles(a.bytes),
                    ].join(' · '),
                    style: TextStyle(fontSize: 12, color: c.text3),
                  ),
                  if (descarga != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 12),
                      child: LinearProgressIndicator(
                        value: descarga,
                        minHeight: 3,
                        color: c.accent,
                        backgroundColor: c.line,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
            ),
            if (descarga != null)
              IconButton(
                tooltip: tr('Cancelar'),
                onPressed: () =>
                    ref.read(descargasDeAudioProvider.notifier).cancelar(a.id),
                icon: Icon(AppIcons.close, color: c.text2),
              )
            else if (!aqui)
              IconButton(
                tooltip: tr('Descargar'),
                onPressed: () => _descargar(context, ref, a),
                icon: Icon(AppIcons.download, color: c.accent),
              )
            else
              PopupMenuButton<void>(
                tooltip: tr('Más opciones'),
                icon: Icon(AppIcons.more, color: c.text2),
                itemBuilder: (BuildContext _) => <PopupMenuEntry<void>>[
                  PopupMenuItem<void>(
                    onTap: () async {
                      if (ref.read(escuchaProvider)?.libro.id == a.id) {
                        await ref.read(escuchaProvider.notifier).cerrar();
                      }
                      await ref
                          .read(audiolibrosRepositoryProvider)
                          .quitarDescarga(a.id);
                    },
                    child: Text(
                      tr('Quitar del teléfono ({t})', <String, Object?>{
                        't': bytesLegibles(a.bytes),
                      }),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
