import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../../core/security/secure_store.dart';
import '../../data/db/database.dart';
import '../sync/application/sync_controller.dart';

/// Cómo va cada descarga en curso, de 0 a 1, por edición.
class DescargasController extends Notifier<Map<String, double>> {
  final Map<String, CancelToken> _cancelar = <String, CancelToken>{};

  @override
  Map<String, double> build() {
    ref.onDispose(() {
      for (final CancelToken token in _cancelar.values) {
        token.cancel();
      }
    });
    return const <String, double>{};
  }

  /// Descarga un libro. Solo se descargan libros, y solo a petición: lo ligero
  /// viaja siempre con la sincronización.
  ///
  /// Con [temporal], el libro va a la caché de lectura sin descargar: se puede
  /// leer ya, pero no cuenta como descargado y se recorta solo.
  Future<String?> descargar(Edicion e, {bool temporal = false}) async {
    final PairedPc? pc = ref.read(syncProvider).pc;
    if (pc == null || state.containsKey(e.id)) {
      return pc == null ? 'sin_pc' : 'en_curso';
    }
    final CancelToken t = CancelToken();
    _cancelar[e.id] = t;
    state = <String, double>{...state, e.id: 0};
    try {
      await ref
          .read(syncProvider.notifier)
          .conPc(
            (PairedPc pc) => ref
                .read(syncRepositoryProvider)
                .descargar(
                  pc,
                  e,
                  cancelar: t,
                  temporal: temporal,
                  progreso: (int r, int total) {
                    if (total > 0 && ref.mounted) {
                      state = <String, double>{...state, e.id: r / total};
                    }
                  },
                ),
          );
      return null;
    } on DioException catch (x) {
      return CancelToken.isCancel(x) ? 'cancelada' : 'error_red';
    } catch (_) {
      return 'error_descarga';
    } finally {
      _cancelar.remove(e.id);
      if (ref.mounted) state = <String, double>{...state}..remove(e.id);
    }
  }

  void cancelar(String id) => _cancelar[id]?.cancel();
}

final NotifierProvider<DescargasController, Map<String, double>>
descargasProvider = NotifierProvider<DescargasController, Map<String, double>>(
  DescargasController.new,
);

/// Cómo va la descarga de una edición, o null si no se está descargando.
final ProviderFamily<double?, String> descargaDe =
    Provider.family<double?, String>(
      (Ref ref, String id) =>
          ref.watch(descargasProvider.select((Map<String, double> m) => m[id])),
    );

typedef EstadoCola = ({
  int total,
  int hechos,
  int fallos,
  bool activa,
  bool pausada,
  String? actual,
});

final colaDescargasProvider = NotifierProvider<ColaDescargas, EstadoCola>(
  ColaDescargas.new,
);

class ColaDescargas extends Notifier<EstadoCola> {
  Completer<void>? _reanudar;
  bool _cancelada = false;

  @override
  EstadoCola build() {
    ref.onDispose(() {
      _cancelada = true;
      _reanudar?.complete();
      _reanudar = null;
    });
    return (
      total: 0,
      hechos: 0,
      fallos: 0,
      activa: false,
      pausada: false,
      actual: null,
    );
  }

  void _publicar({
    bool? activa,
    String? actual,
    int hechos = 0,
    int fallos = 0,
  }) {
    state = (
      total: state.total,
      hechos: state.hechos + hechos,
      fallos: state.fallos + fallos,
      activa: activa ?? state.activa,
      pausada: _reanudar != null,
      actual: actual,
    );
  }

  Future<void> iniciar(List<Edicion> libros) async {
    if (state.activa || libros.isEmpty) return;
    _cancelada = false;
    state = (
      total: libros.length,
      hechos: 0,
      fallos: 0,
      activa: true,
      pausada: false,
      actual: null,
    );
    final DescargasController descargas = ref.read(descargasProvider.notifier);
    try {
      for (final Edicion libro in libros) {
        while (!_cancelada) {
          final pausa = _reanudar;
          if (pausa != null) await pausa.future;
          if (_cancelada) break;
          _publicar(actual: libro.id);
          final String? error = await descargas.descargar(libro);
          if (_cancelada) break;
          if (error == 'cancelada' && _interrumpida) {
            _interrumpida = false;
            continue;
          }
          _interrumpida = false;
          _publicar(
            hechos: error == null ? 1 : 0,
            fallos: error == null ? 0 : 1,
          );
          break;
        }
        if (_cancelada) break;
      }
    } finally {
      if (ref.mounted) _publicar(activa: false);
    }
  }

  bool _interrumpida = false;

  void pausar() {
    if (!state.activa || state.pausada) return;
    _reanudar = Completer<void>();
    final String? id = state.actual;
    if (id != null) {
      _interrumpida = true;
      ref.read(descargasProvider.notifier).cancelar(id);
    }
    _publicar(actual: id);
  }

  void reanudar() {
    _reanudar?.complete();
    _reanudar = null;
    _publicar(actual: state.actual);
  }

  void cancelar() {
    _cancelada = true;
    final String? id = state.actual;
    if (id != null) ref.read(descargasProvider.notifier).cancelar(id);
    reanudar();
  }
}
