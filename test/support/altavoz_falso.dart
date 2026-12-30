import 'dart:async';

import 'package:nb_books_mobile/features/audiobooks/altavoz.dart';

/// Un altavoz que no suena: apunta lo que se le pide y se avanza a mano.
class AltavozFalso implements Altavoz {
  final StreamController<SonidoActual> _estado =
      StreamController<SonidoActual>.broadcast(sync: true);
  final StreamController<MandoDelSistema> botones =
      StreamController<MandoDelSistema>.broadcast(sync: true);
  final List<FichaDeAudio> fichas = <FichaDeAudio>[];
  bool abierto = false;
  bool sonando = false;
  int ms = 0;
  double ritmo = 1;
  double nivel = 1;

  /// Cada volumen pedido, y si sonaba al pedirlo.
  final List<(double, bool)> niveles = <(double, bool)>[];

  void avanzar(int hasta, {bool terminado = false}) {
    ms = hasta;
    _estado.add((sonando: sonando, posicionMs: ms, terminado: terminado));
  }

  @override
  Stream<SonidoActual> get estado => _estado.stream;
  @override
  Stream<MandoDelSistema> get mandos => botones.stream;

  @override
  Future<void> abrir(
    String ruta,
    FichaDeAudio ficha, {
    required int desdeMs,
  }) async {
    abierto = true;
    ms = desdeMs;
    fichas.add(ficha);
  }

  @override
  Future<void> reproducir() async {
    sonando = true;
    avanzar(ms);
  }

  @override
  Future<void> pausar() async {
    sonando = false;
    // Como el de verdad: avisa después, no dentro de la llamada.
    scheduleMicrotask(() => avanzar(ms));
  }

  @override
  Future<void> irA(int destino) async => ms = destino;
  @override
  Future<void> velocidad(double v) async => ritmo = v;
  @override
  Future<void> volumen(double v) async {
    nivel = v;
    niveles.add((v, sonando));
  }

  @override
  void anunciar(FichaDeAudio ficha) => fichas.add(ficha);
  @override
  Future<void> cerrar() async {
    abierto = false;
    sonando = false;
  }
}
