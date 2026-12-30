import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import 'altavoz.dart';

/// El altavoz de verdad: suena con la pantalla apagada, sale en la pantalla de bloqueo
/// y obedece a los auriculares.
///
/// El servicio del sistema arranca con el primer audiolibro y no con la app: quien no
/// escucha no lo paga al abrirla.
class AltavozDelTelefono implements Altavoz {
  final StreamController<SonidoActual> _estado =
      StreamController<SonidoActual>.broadcast();
  final StreamController<MandoDelSistema> _mandos =
      StreamController<MandoDelSistema>.broadcast();
  Future<_Sesion>? _sesion;

  @override
  Stream<SonidoActual> get estado => _estado.stream;
  @override
  Stream<MandoDelSistema> get mandos => _mandos.stream;

  Future<_Sesion> _abierta() async {
    final Future<_Sesion> f = _sesion ??= AudioService.init<_Sesion>(
      builder: () => _Sesion(_estado, _mandos),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.nbbooks.audiolibros',
        androidNotificationChannelName: 'NB Books',
        androidNotificationIcon: 'drawable/ic_stat_book',
        rewindInterval: Duration(seconds: 15),
        fastForwardInterval: Duration(seconds: 30),
      ),
    );
    try {
      return await f;
    } catch (_) {
      // Un arranque fallido no deja la app muda hasta cerrarla.
      _sesion = null;
      rethrow;
    }
  }

  @override
  Future<void> abrir(
    String ruta,
    FichaDeAudio ficha, {
    required int desdeMs,
  }) async => (await _abierta()).abrir(ruta, ficha, desdeMs);

  @override
  Future<void> reproducir() async => (await _abierta()).play();
  @override
  Future<void> pausar() async => (await _abierta()).pause();
  @override
  Future<void> irA(int ms) async =>
      (await _abierta()).seek(Duration(milliseconds: ms));
  @override
  Future<void> velocidad(double v) async => (await _abierta()).setSpeed(v);
  @override
  Future<void> volumen(double v) async => (await _abierta()).volumen(v);
  @override
  void anunciar(FichaDeAudio ficha) =>
      unawaited(_sesion?.then((_Sesion s) => s.anunciar(ficha)));
  @override
  Future<void> cerrar() async => (await _abierta()).stop();
}

class _Sesion extends BaseAudioHandler {
  _Sesion(this._estado, this._mandos) {
    unawaited(_atender());
    _player.playbackEventStream.listen(
      (_) => _publicar(),
      // Lo que falla al abrir ya lo cuenta `abrir`.
      onError: (Object _) {},
    );
    _player.playingStream.listen((_) => _publicar());
    _player
        .createPositionStream(
          minPeriod: const Duration(milliseconds: 100),
          maxPeriod: const Duration(milliseconds: 250),
        )
        .listen((_) => _contar());
  }

  final StreamController<SonidoActual> _estado;
  final StreamController<MandoDelSistema> _mandos;

  // Las interrupciones se atienden aquí: las del reproductor no distinguen lo que
  // pausó la persona de lo que pausó una llamada.
  final AudioPlayer _player = AudioPlayer(handleInterruptions: false);
  bool _abierto = false;

  Future<void> _atender() async {
    final AudioSession s = await AudioSession.instance;
    await s.configure(const AudioSessionConfiguration.speech());
    bool seguir = false;
    s.interruptionEventStream.listen((AudioInterruptionEvent e) {
      if (e.begin) {
        // Una voz a medio volumen no se entiende: se para siempre, también cuando el
        // sistema solo pediría bajarla.
        seguir = seguir || _player.playing;
        unawaited(_player.pause());
      } else {
        if (seguir && e.type != AudioInterruptionType.unknown) {
          unawaited(play());
        }
        seguir = false;
      }
    });
    // Se desconectaron los auriculares.
    s.becomingNoisyEventStream.listen((_) => unawaited(_player.pause()));
  }

  Future<void> abrir(String ruta, FichaDeAudio ficha, int desdeMs) async {
    _abierto = false;
    anunciar(ficha);
    await _player.setFilePath(
      ruta,
      initialPosition: Duration(milliseconds: desdeMs),
    );
    _abierto = true;
    _publicar();
  }

  void anunciar(FichaDeAudio f) => mediaItem.add(
    MediaItem(
      id: f.id,
      title: f.capitulo ?? f.titulo,
      album: f.titulo,
      artist: f.capitulo == null || f.autor.isEmpty
          ? f.autor
          : '${f.titulo} · ${f.autor}',
      duration: f.duracion,
      artUri: f.portada == null ? null : Uri.file(f.portada!),
    ),
  );

  Future<void> volumen(double v) {
    return _player.setVolume(v);
  }

  void _contar() {
    if (!_abierto) return;
    _estado.add((
      sonando: _player.playing,
      posicionMs: _player.position.inMilliseconds,
      terminado: _player.processingState == ProcessingState.completed,
    ));
  }

  void _publicar() {
    final bool suena = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: <MediaControl>[
          MediaControl.rewind,
          suena ? MediaControl.pause : MediaControl.play,
          MediaControl.fastForward,
        ],
        androidCompactActionIndices: const <int>[0, 1, 2],
        systemActions: const <MediaAction>{
          MediaAction.seek,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
        },
        processingState: !_abierto
            ? AudioProcessingState.loading
            : switch (_player.processingState) {
                ProcessingState.idle => AudioProcessingState.idle,
                ProcessingState.loading => AudioProcessingState.loading,
                ProcessingState.buffering => AudioProcessingState.buffering,
                ProcessingState.ready => AudioProcessingState.ready,
                ProcessingState.completed => AudioProcessingState.completed,
              },
        playing: suena,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
      ),
    );
    _contar();
    // Al acabar, el reproductor sigue «sonando» en silencio y retendría el servicio.
    // En otro paso: esto corre dentro de un aviso suyo, y no admite otro a la vez.
    if (suena && _player.processingState == ProcessingState.completed) {
      scheduleMicrotask(() => unawaited(_player.pause()));
    }
  }

  // `play` no acaba hasta que se para: quien lo pide no lo espera.
  @override
  Future<void> play() async => unawaited(_player.play());
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> seek(Duration position) => _player.seek(position);
  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);
  @override
  Future<void> rewind() async => _mandos.add(MandoDelSistema.atras);
  @override
  Future<void> fastForward() async => _mandos.add(MandoDelSistema.adelante);
  @override
  Future<void> skipToPrevious() async =>
      _mandos.add(MandoDelSistema.capituloAnterior);
  @override
  Future<void> skipToNext() async =>
      _mandos.add(MandoDelSistema.capituloSiguiente);

  @override
  Future<void> stop() async {
    _abierto = false;
    await _player.stop();
    mediaItem.add(null);
    await super.stop();
  }
}
