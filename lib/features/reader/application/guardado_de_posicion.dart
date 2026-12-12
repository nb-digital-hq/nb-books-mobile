import 'dart:async';

/// Agrupa movimientos del lector y conserva en orden las escrituras en vuelo.
class GuardadoDePosicion {
  Timer? _espera;
  Future<void> Function()? _pendiente;
  Future<void> _enCurso = Future<void>.value();

  void programar(Future<void> Function() guardar) {
    _espera?.cancel();
    _pendiente = guardar;
    _espera = Timer(const Duration(milliseconds: 500), () {
      unawaited(vaciar());
    });
  }

  Future<void> vaciar() {
    _espera?.cancel();
    final guardar = _pendiente;
    _pendiente = null;
    if (guardar != null) {
      _enCurso = _enCurso.then((_) => guardar());
    }
    return _enCurso;
  }
}
