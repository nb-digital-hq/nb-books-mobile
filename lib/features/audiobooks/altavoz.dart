import 'dart:async';

/// Lo que el sistema enseña de lo que suena: en la pantalla de bloqueo, en los
/// auriculares y en el coche.
typedef FichaDeAudio = ({
  String id,
  String titulo,
  String autor,
  String? capitulo,
  String? portada,
  Duration duracion,
});

/// Un botón del sistema: la notificación, los auriculares o el coche.
enum MandoDelSistema { atras, adelante, capituloAnterior, capituloSiguiente }

typedef SonidoActual = ({bool sonando, int posicionMs, bool terminado});

/// Lo que hace sonar un archivo. El resto de la app no sabe con qué: así lo que se
/// decide al escuchar se prueba sin audio.
abstract interface class Altavoz {
  /// Cómo va. Emite al menos un par de veces por segundo mientras suena.
  Stream<SonidoActual> get estado;
  Stream<MandoDelSistema> get mandos;

  Future<void> abrir(String ruta, FichaDeAudio ficha, {required int desdeMs});
  Future<void> reproducir();
  Future<void> pausar();
  Future<void> irA(int ms);
  Future<void> velocidad(double v);
  Future<void> volumen(double v);

  /// Cambia lo que enseña el sistema, sin tocar lo que suena.
  void anunciar(FichaDeAudio ficha);
  Future<void> cerrar();
}
