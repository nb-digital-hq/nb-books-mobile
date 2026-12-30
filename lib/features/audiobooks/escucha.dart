import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../core/network/nb_api_client.dart';
import '../../core/security/secure_store.dart';
import '../../data/db/database.dart';
import '../library/application/biblioteca.dart';
import '../sync/application/sync_controller.dart';
import 'altavoz.dart';
import 'audiolibro.dart';
import 'audiolibros_repository.dart';

const String kVelocidad = 'audiolibro_velocidad';

/// Cada cuánto se apunta por dónde se va, mientras suena.
const int _apuntarCadaMs = 10000;

/// Con qué suena. Lo fija `main`.
final Provider<Altavoz> altavozProvider = Provider<Altavoz>(
  (Ref ref) => throw UnimplementedError('altavozProvider se fija en main()'),
);

final Provider<AudiolibrosRepository> audiolibrosRepositoryProvider =
    Provider<AudiolibrosRepository>((Ref ref) {
      final SecureStore store = ref.watch(secureStoreProvider);
      return AudiolibrosRepository(
        db: ref.watch(databaseProvider),
        dioFor: (PairedPc pc) => NbApiClient.create(
          baseUrl: pc.baseUrl,
          fingerprint: pc.fingerprint,
          token: store.deviceToken,
        ),
        carpeta: Directory('${ref.watch(documentosProvider).path}/audiolibros'),
      );
    });

final StreamProvider<List<Audiolibro>> audiolibrosProvider =
    StreamProvider<List<Audiolibro>>(
      (Ref ref) => ref.watch(databaseProvider).vigilarAudiolibros(),
    );

/// Cómo se apaga sola: a una hora, o al llegar a un punto del audio.
sealed class Sueno {
  const Sueno();
}

class SuenoALas extends Sueno {
  const SuenoALas(this.minutos, this.hora);
  final int minutos;
  final DateTime hora;
}

/// «Este capítulo» es el que suena al pedirlo, no aquel al que se salte después.
class SuenoEn extends Sueno {
  const SuenoEn(this.ms);
  final int ms;
}

/// Lo que se está escuchando.
class Escucha {
  const Escucha({
    required this.libro,
    required this.edicion,
    required this.detalle,
    this.ms = 0,
    this.sonando = false,
    this.velocidad = 1,
    this.sueno,
    this.quedaDeSuenoMs,
  });

  final Audiolibro libro;
  final Edicion? edicion;
  final DetalleDeAudiolibro detalle;
  final int ms;
  final bool sonando;
  final double velocidad;
  final Sueno? sueno;
  final int? quedaDeSuenoMs;

  String get titulo => edicion?.titulo ?? libro.titulo;
  int get indiceDeCapitulo => tramoEn(detalle.capitulos, ms);
  int get indiceDeFrase => tramoEn(detalle.frases, ms);
  Capitulo? get capitulo =>
      indiceDeCapitulo < 0 ? null : detalle.capitulos[indiceDeCapitulo];

  Escucha con({
    int? ms,
    bool? sonando,
    double? velocidad,
    (Sueno?, int?)? sueno,
  }) => Escucha(
    libro: libro,
    edicion: edicion,
    detalle: detalle,
    ms: ms ?? this.ms,
    sonando: sonando ?? this.sonando,
    velocidad: velocidad ?? this.velocidad,
    sueno: sueno == null ? this.sueno : sueno.$1,
    quedaDeSuenoMs: sueno == null ? quedaDeSuenoMs : sueno.$2,
  );
}

/// El audiolibro que suena. Uno para toda la app: sigue al cambiar de pestaña y con
/// la pantalla apagada.
class EscuchaController extends Notifier<Escucha?> {
  final List<StreamSubscription<Object?>> _oidos =
      <StreamSubscription<Object?>>[];
  Timer? _reloj;
  int _apuntado = 0;
  int _turno = 0;

  /// La hora. Se cambia en las pruebas del temporizador.
  DateTime Function() ahora = DateTime.now;

  Altavoz get _altavoz => ref.read(altavozProvider);

  @override
  Escucha? build() {
    ref.onDispose(_soltar);
    return null;
  }

  void _soltar() {
    _reloj?.cancel();
    _reloj = null;
    for (final StreamSubscription<Object?> o in _oidos) {
      unawaited(o.cancel());
    }
    _oidos.clear();
  }

  /// Abre uno descargado donde se dejó y lo pone a sonar. Uno terminado empieza de
  /// nuevo. Devuelve si pudo.
  Future<bool> abrir(Audiolibro a) async {
    if (state?.libro.id == a.id) {
      await reproducir();
      return true;
    }
    await cerrar();
    final String? ruta = a.ruta;
    if (ruta == null || !File(ruta).existsSync()) return false;
    final int mio = ++_turno;
    final AppDatabase db = ref.read(databaseProvider);
    final Edicion? edicion = await db.edicion(a.edicion);
    final double velocidad =
        double.tryParse(await db.ajuste(kVelocidad) ?? '') ?? 1;
    if (mio != _turno) return false;
    final int desde = a.terminado ? 0 : a.posicionMs;
    final Escucha nueva = Escucha(
      libro: a,
      edicion: edicion,
      detalle: a.detalle == null
          ? const DetalleDeAudiolibro()
          : DetalleDeAudiolibro.de(a.detalle!),
      ms: desde,
      velocidad: velocidad,
    );
    try {
      await _altavoz.abrir(ruta, _ficha(nueva), desdeMs: desde);
      if (mio != _turno) return false;
      await _altavoz.velocidad(velocidad);
      await _altavoz.volumen(1);
    } catch (_) {
      return false;
    }
    if (mio != _turno) return false;
    _apuntado = desde;
    state = nueva;
    _oidos
      ..add(_altavoz.estado.listen(_oir))
      ..add(_altavoz.mandos.listen(_mandar))
      ..add(db.vigilarAudiolibros().listen(_siSigueAqui));
    await _altavoz.reproducir();
    return true;
  }

  void _oir(SonidoActual s) {
    final Escucha? e = state;
    if (e == null) return;
    final Escucha nueva = e.con(
      ms: s.terminado ? e.libro.duracionMs : s.posicionMs,
      sonando: s.sonando && !s.terminado,
    );
    state = nueva;
    final bool paro = e.sonando && !nueva.sonando;
    if (paro || (nueva.ms - _apuntado).abs() >= _apuntarCadaMs) _apuntar();
    if (nueva.indiceDeCapitulo != e.indiceDeCapitulo) {
      _altavoz.anunciar(_ficha(nueva));
    }
    if (s.terminado) {
      dormir(null);
    } else if (nueva.sueno is SuenoEn) {
      _contarSueno();
    }
    // Al parar, el PC se entera: es cuando se cambia de aparato.
    if (paro) unawaited(ref.read(syncProvider.notifier).sincronizar());
  }

  /// Si se quita del teléfono o su libro desaparece del PC, deja de sonar: su archivo
  /// ya no está, y la barra enseñaría algo que no se puede volver a abrir.
  void _siSigueAqui(List<Audiolibro> todos) {
    final String? id = state?.libro.id;
    if (id == null) return;
    if (!todos.any((Audiolibro a) => a.id == id && a.ruta != null)) {
      unawaited(cerrar());
    }
  }

  void _mandar(MandoDelSistema m) => switch (m) {
    MandoDelSistema.atras => saltar(-15),
    MandoDelSistema.adelante => saltar(30),
    MandoDelSistema.capituloAnterior => cambiarCapitulo(-1),
    MandoDelSistema.capituloSiguiente => cambiarCapitulo(1),
  };

  FichaDeAudio _ficha(Escucha e) => (
    id: e.libro.id,
    titulo: e.titulo,
    autor: e.edicion == null ? '' : autoresDe(e.edicion!),
    capitulo: e.capitulo?.titulo,
    portada: e.edicion?.rutaPortada,
    duracion: Duration(milliseconds: e.libro.duracionMs),
  );

  Future<void> reproducir() async {
    final Escucha? e = state;
    if (e == null) return;
    if (e.ms >= e.libro.duracionMs - 250) await irA(0);
    await _altavoz.reproducir();
  }

  Future<void> pausar() async {
    if (state != null) await _altavoz.pausar();
  }

  Future<void> alternar() =>
      (state?.sonando ?? false) ? pausar() : reproducir();

  Future<void> irA(int ms) async {
    final Escucha? e = state;
    if (e == null) return;
    final int destino = ms.clamp(0, e.libro.duracionMs);
    final Escucha nueva = e.con(ms: destino);
    state = nueva;
    if (nueva.indiceDeCapitulo != e.indiceDeCapitulo) {
      _altavoz.anunciar(_ficha(nueva));
    }
    _apuntar();
    await _altavoz.irA(destino);
  }

  Future<void> saltar(int segundos) => irA((state?.ms ?? 0) + segundos * 1000);

  Future<void> cambiarCapitulo(int pasos) async {
    final Escucha? e = state;
    if (e == null) return;
    final int? destino = destinoDeCapitulo(e.detalle.capitulos, e.ms, pasos);
    if (destino != null) await irA(destino);
  }

  Future<void> fijarVelocidad(double v) async {
    state = state?.con(velocidad: v);
    await _altavoz.velocidad(v);
    await ref.read(databaseProvider).fijarAjuste(kVelocidad, '$v');
  }

  /// Pone el temporizador de sueño, lo cambia o lo quita.
  void dormir(Sueno? modo) {
    _reloj?.cancel();
    _reloj = null;
    if (state == null) return;
    state = state!.con(sueno: (modo, null));
    unawaited(_altavoz.volumen(1));
    if (modo == null) return;
    _contarSueno();
    if (modo is SuenoALas) {
      _reloj = Timer.periodic(
        const Duration(milliseconds: 500),
        (_) => _contarSueno(),
      );
    }
  }

  void dormirEn(int minutos) =>
      dormir(SuenoALas(minutos, ahora().add(Duration(minutes: minutos))));

  void dormirAlAcabarElCapitulo() {
    final Escucha? e = state;
    if (e != null) dormir(SuenoEn(e.capitulo?.hastaMs ?? e.libro.duracionMs));
  }

  void _contarSueno() {
    final Escucha? e = state;
    final Sueno? modo = e?.sueno;
    if (e == null || modo == null) return;
    final int queda = switch (modo) {
      SuenoALas(:final DateTime hora) =>
        hora.difference(ahora()).inMilliseconds,
      SuenoEn(:final int ms) => ((ms - e.ms) / e.velocidad).round(),
    };
    if (queda <= 0) {
      // Primero se calla y luego recupera el volumen: al revés despertaría.
      _reloj?.cancel();
      _reloj = null;
      state = e.con(sueno: (null, null));
      unawaited(pausar().then((_) => _altavoz.volumen(1)));
      return;
    }
    state = e.con(sueno: (modo, math.max(0, queda)));
    unawaited(_altavoz.volumen(volumenAlDormir(queda)));
  }

  void _apuntar() {
    final Escucha? e = state;
    if (e == null || e.ms == _apuntado) return;
    _apuntado = e.ms;
    unawaited(ref.read(audiolibrosRepositoryProvider).apuntar(e.libro, e.ms));
  }

  Future<void> cerrar() async {
    _turno++;
    if (state == null) return;
    _apuntar();
    _soltar();
    state = null;
    await _altavoz.cerrar();
    unawaited(ref.read(syncProvider.notifier).sincronizar());
  }
}

final NotifierProvider<EscuchaController, Escucha?> escuchaProvider =
    NotifierProvider<EscuchaController, Escucha?>(EscuchaController.new);

/// Cómo va cada descarga de audio en curso, de 0 a 1.
class DescargasDeAudio extends Notifier<Map<String, double>> {
  final Map<String, CancelToken> _cancelar = <String, CancelToken>{};

  @override
  Map<String, double> build() {
    ref.onDispose(() {
      for (final CancelToken t in _cancelar.values) {
        t.cancel();
      }
    });
    return const <String, double>{};
  }

  /// Descarga uno. Devuelve el fallo, o null si llegó o se canceló.
  Future<String?> descargar(Audiolibro a) async {
    if (ref.read(syncProvider).pc == null) return 'sin_pc';
    if (state.containsKey(a.id)) return null;
    final CancelToken t = _cancelar[a.id] = CancelToken();
    state = <String, double>{...state, a.id: 0};
    try {
      await ref
          .read(syncProvider.notifier)
          .conPc(
            (PairedPc pc) => ref
                .read(audiolibrosRepositoryProvider)
                .descargar(
                  pc,
                  a,
                  cancelar: t,
                  progreso: (int r, int total) {
                    // A pasos del 1 %: repintar por cada trozo de red no se ve.
                    final double p = total > 0 ? r / total : 0;
                    if (ref.mounted && p - (state[a.id] ?? 0) >= 0.01) {
                      state = <String, double>{...state, a.id: p};
                    }
                  },
                ),
          );
      return null;
    } on DioException catch (x) {
      return CancelToken.isCancel(x) ? null : 'error_red';
    } catch (_) {
      return 'error_descarga';
    } finally {
      _cancelar.remove(a.id);
      if (ref.mounted) state = <String, double>{...state}..remove(a.id);
    }
  }

  void cancelar(String id) => _cancelar[id]?.cancel();
}

final NotifierProvider<DescargasDeAudio, Map<String, double>>
descargasDeAudioProvider =
    NotifierProvider<DescargasDeAudio, Map<String, double>>(
      DescargasDeAudio.new,
    );
