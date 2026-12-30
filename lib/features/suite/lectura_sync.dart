import 'dart:convert';

/// Formato de los mensajes del ámbito `nb.books/reading.sync` de NB Mesh 1.1.
///
/// Es el mismo que codifica NB Books en el PC (`src-tauri/src/suite/lectura_sync.rs`);
/// los vectores de prueba de los dos lados son idénticos. La obra se identifica por el
/// SHA-256 de su contenido y la posición es siempre un Locator, nunca un entero.

/// Tamaño máximo del cuerpo de un mensaje de datos de NB Mesh 1.1 (48 KiB).
const int maxCuerpoLectura = 48 * 1024;

/// Obras como máximo en una solicitud.
const int maxObrasLectura = 64;

final RegExp _obra = RegExp(r'^[0-9a-f]{64}$');

/// Mensaje del ámbito `reading.sync`.
sealed class MensajeLectura {
  const MensajeLectura();

  Map<String, Object?> aJson();

  /// Cuerpo listo para enviar, o `null` si no cumple el contrato.
  Map<String, Object?>? cuerpo() {
    if (!valido) return null;
    final Map<String, Object?> j = aJson();
    return utf8.encode(jsonEncode(j)).length <= maxCuerpoLectura ? j : null;
  }

  bool get valido;

  /// Lee un cuerpo recibido; `null` si no es del esquema o se sale de los límites.
  static MensajeLectura? desde(Object? cuerpo) {
    if (cuerpo is! Map<String, Object?>) return null;
    try {
      if (utf8.encode(jsonEncode(cuerpo)).length > maxCuerpoLectura) {
        return null;
      }
    } on JsonUnsupportedObjectError {
      return null;
    }
    final MensajeLectura? m = switch (cuerpo['t']) {
      'posicion' => _posicion(cuerpo),
      'solicitud' => _solicitud(cuerpo),
      _ => null,
    };
    return (m != null && m.valido) ? m : null;
  }

  static PosicionLectura? _posicion(Map<String, Object?> c) {
    const Set<String> campos = <String>{
      't',
      'obra',
      'locator',
      'progreso',
      'actualizado',
    };
    if (!campos.containsAll(c.keys) || c.length != campos.length) return null;
    final Object? obra = c['obra'];
    final Object? locator = c['locator'];
    final Object? progreso = c['progreso'];
    final Object? actualizado = c['actualizado'];
    if (obra is! String ||
        locator is! Map<String, Object?> ||
        progreso is! num ||
        actualizado is! int ||
        actualizado < 0) {
      return null;
    }
    return PosicionLectura(
      obra: obra,
      locator: locator,
      progreso: progreso.toDouble(),
      actualizado: actualizado,
    );
  }

  static SolicitudLectura? _solicitud(Map<String, Object?> c) {
    if (c.length != 2 || c['obras'] is! List<Object?>) return null;
    final List<Object?> obras = c['obras']! as List<Object?>;
    if (obras.any((Object? o) => o is! String)) return null;
    return SolicitudLectura(obras.cast<String>());
  }
}

/// Dónde va la lectura de una obra en el equipo que lo envía.
final class PosicionLectura extends MensajeLectura {
  const PosicionLectura({
    required this.obra,
    required this.locator,
    required this.progreso,
    required this.actualizado,
  });

  final String obra;
  final Map<String, Object?> locator;
  final double progreso;
  final int actualizado;

  @override
  bool get valido =>
      _obra.hasMatch(obra) &&
      progreso.isFinite &&
      progreso >= 0 &&
      progreso <= 1;

  @override
  Map<String, Object?> aJson() => <String, Object?>{
    't': 'posicion',
    'obra': obra,
    'locator': locator,
    'progreso': progreso,
    'actualizado': actualizado,
  };
}

/// Pide la posición de unas obras.
final class SolicitudLectura extends MensajeLectura {
  const SolicitudLectura(this.obras);

  final List<String> obras;

  @override
  bool get valido =>
      obras.isNotEmpty &&
      obras.length <= maxObrasLectura &&
      obras.every(_obra.hasMatch);

  @override
  Map<String, Object?> aJson() => <String, Object?>{
    't': 'solicitud',
    'obras': obras,
  };
}

/// Si una posición remota sustituye a la local: gana la más reciente y, con el
/// mismo reloj, la que va más adelante. Igual que en el PC.
bool ganaRemota(({int t, double p})? local, ({int t, double p}) remota) {
  if (local == null) return true;
  return remota.t > local.t || (remota.t == local.t && remota.p > local.p);
}
