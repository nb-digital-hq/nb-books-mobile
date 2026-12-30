import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/widgets/app_icons.dart';
import '../../shared/widgets/aviso.dart';
import '../../shared/widgets/sub_header.dart';
import '../suite/copias_suite.dart';
import 'ajustes_comunes.dart';

/// "Copias de seguridad": las que la app hace sola cada día, guardarse una fuera del teléfono
/// y recuperar de cualquiera lo que falte.
class CopiasScreen extends ConsumerStatefulWidget {
  const CopiasScreen({super.key});

  @override
  ConsumerState<CopiasScreen> createState() => _CopiasScreenState();
}

class _CopiasScreenState extends ConsumerState<CopiasScreen> {
  List<File> _copias = const <File>[];
  bool _ocupado = false;

  Directory get _dir =>
      Directory(p.join(ref.read(documentosProvider).path, 'copias'));

  @override
  void initState() {
    super.initState();
    _copias = _leer();
  }

  /// La más reciente primero.
  List<File> _leer() => copiasEn(_dir).reversed.toList();

  Future<void> _hacer(Future<String?> Function() que, String fallo) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    String? mensaje;
    try {
      mensaje = await que();
    } on CopiaIlegible {
      mensaje = tr(
        'Ese archivo no es una copia de NB Books que se pueda leer aquí.',
      );
    } on Object {
      mensaje = fallo;
    }
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _copias = _leer();
    });
    if (mensaje != null) avisar(context, mensaje);
  }

  Future<void> _guardarFuera() => _hacer(() async {
    final File f = await hacerCopia(ref.read(databaseProvider), _dir);
    final Uri? donde = await FilePicker.saveFile(
      fileName: p.basename(f.path),
      bytes: await f.readAsBytes(),
      mimeType: 'application/octet-stream',
    );
    return donde == null ? null : tr('Copia guardada.');
  }, tr('No se pudo guardar la copia.'));

  Future<void> _deArchivo() => _hacer(() async {
    final List<PlatformFile> l = await FilePicker.pickFiles();
    final String? ruta = l.firstOrNull?.path;
    return ruta == null ? null : _recuperar(File(ruta));
  }, tr('No se pudo leer esa copia.'));

  Future<String> _recuperar(File f) async {
    final Recuperado r = await recuperarDeCopia(ref.read(databaseProvider), f);
    final String hecho = r.cosas == 0
        ? tr('No faltaba nada: ya lo tienes todo.')
        : tr('Recuperado: {n}.', <String, Object?>{'n': r.cosas});
    return r.librosQueFaltan == 0
        ? hecho
        : '$hecho ${tr('Hay más en {n} libros que no están en este teléfono: añádelos y repite.', <String, Object?>{'n': r.librosQueFaltan})}';
  }

  Future<void> _confirmar(File f) async {
    final bool? si = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('¿Recuperar lo que falte?')),
        content: Text(
          tr(
            'Se suma lo de esa copia que aquí no esté. Lo que tienes ahora no se cambia ni se borra.',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Recuperar')),
          ),
        ],
      ),
    );
    if (si ?? false) {
      await _hacer(() => _recuperar(f), tr('No se pudo leer esa copia.'));
    }
  }

  static String _cuando(File f) {
    final DateTime d = fechaDeCopia(f).toLocal();
    String n(int x) => x.toString().padLeft(2, '0');
    return '${n(d.day)}/${n(d.month)}/${d.year} · ${n(d.hour)}:${n(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: <Widget>[
            SubHeader(title: tr('Copias de seguridad')),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
              child: Text(
                tr(
                  'Guardan por dónde vas en cada libro, tus notas y marcas, tus tarjetas y tus repasos. Los libros no van dentro.',
                ),
                style: TextStyle(fontSize: 14, height: 1.45, color: c.text2),
              ),
            ),
            FilaAjuste(
              icono: AppIcons.save,
              titulo: tr('Guardar una copia fuera'),
              subtitulo: tr(
                'Donde elijas. Sirve si cambias de teléfono o quitas la app.',
              ),
              alPulsar: _ocupado ? null : () => unawaited(_guardarFuera()),
            ),
            FilaAjuste(
              icono: AppIcons.import,
              titulo: tr('Recuperar de un archivo'),
              subtitulo: tr('Suma lo que falte, sin tocar lo que ya tienes.'),
              alPulsar: _ocupado ? null : () => unawaited(_deArchivo()),
            ),
            EtiquetaDeSeccion(tr('Las que se hacen solas')),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
              child: Text(
                _copias.isEmpty
                    ? tr('Todavía no hay ninguna. La app hace una al día.')
                    : tr(
                        'Una al día, y se conservan las {n} últimas.',
                        <String, Object?>{'n': copiasConservadas},
                      ),
                style: TextStyle(fontSize: 13.5, height: 1.4, color: c.text2),
              ),
            ),
            for (final File f in _copias)
              FilaAjuste(
                icono: AppIcons.history,
                titulo: _cuando(f),
                subtitulo: tr('Toca para recuperar lo que falte'),
                alPulsar: _ocupado ? null : () => unawaited(_confirmar(f)),
              ),
          ],
        ),
      ),
    );
  }
}
