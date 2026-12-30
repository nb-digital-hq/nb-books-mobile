import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';

/// Música de lectura con NB Sound Mobile (contrato de integración de la suite 1.1).
///
/// Opcional y apagada de fábrica. NB Books Mobile pide las listas al proveedor
/// `com.nbsound.nb_sound_mobile.suite` (método `playlists`, protegido por el permiso de
/// firma `…permission.SUITE`) y, al elegir una, le pide `reproducir`: NB Sound Mobile
/// abre la lista y suena. Nada sale del teléfono. Si NB Sound Mobile no está, o tiene
/// apagado «Apps de la suite» (`SUITE_APPS_OFF`), la función se queda deshabilitada y la
/// interfaz explica por qué.

/// Clave del ajuste local (`'1'` encendido).
const String kMusicaDeLectura = 'suite_musica_lectura';

/// Una lista de NB Sound Mobile.
class ListaNbSound {
  const ListaNbSound({
    required this.id,
    required this.nombre,
    required this.canciones,
  });

  final String id;
  final String nombre;
  final int canciones;

  static final RegExp _id = RegExp(r'^(pc|local):\d{1,18}$');

  /// Lee la respuesta de `playlists`; descarta entradas mal formadas. Cota: 200 listas.
  static List<ListaNbSound> desdeJson(String json) {
    final Object? v;
    try {
      v = jsonDecode(json);
    } on FormatException {
      return const <ListaNbSound>[];
    }
    if (v is! List) return const <ListaNbSound>[];
    final List<ListaNbSound> salida = <ListaNbSound>[];
    for (final Object? e in v) {
      if (e is! Map) continue;
      final Object? id = e['id'];
      final Object? nombre = e['nombre'];
      final Object? canciones = e['canciones'];
      if (id is! String || !_id.hasMatch(id)) continue;
      if (nombre is! String || nombre.isEmpty || nombre.length > 200) continue;
      salida.add(
        ListaNbSound(
          id: id,
          nombre: nombre,
          canciones: canciones is int && canciones >= 0 ? canciones : 0,
        ),
      );
      if (salida.length >= 200) break;
    }
    return salida;
  }
}

/// Por qué no hay listas.
enum MotivoSinMusica { sinApp, appsApagadas, sinPermiso, fallo }

/// Resultado de pedir las listas.
class ListasNbSound {
  const ListasNbSound.ok(this.listas) : motivo = null;
  const ListasNbSound.sin(this.motivo) : listas = const <ListaNbSound>[];

  final List<ListaNbSound> listas;
  final MotivoSinMusica? motivo;
}

MotivoSinMusica _motivo(String? codigo) => switch (codigo) {
  'SUITE_APPS_OFF' => MotivoSinMusica.appsApagadas,
  'SUITE_PERMISSION' || 'SUITE_FORBIDDEN' => MotivoSinMusica.sinPermiso,
  'SUITE_NO_APP' => MotivoSinMusica.sinApp,
  _ => MotivoSinMusica.fallo,
};

/// Acceso a NB Sound Mobile desde el canal del sistema.
class NbSoundMobile {
  const NbSoundMobile([MethodChannel? canal])
    : _canal = canal ?? const MethodChannel('com.nbbooks/sistema');

  final MethodChannel _canal;

  /// Si NB Sound Mobile está instalado (en iOS no se puede saber: falso).
  Future<bool> instalado() async {
    try {
      return await _canal.invokeMethod<bool>('soundInstalado') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Las listas de NB Sound Mobile.
  Future<ListasNbSound> listas() async {
    try {
      final Map<Object?, Object?>? r = await _canal
          .invokeMethod<Map<Object?, Object?>>('soundPlaylists');
      if (r == null) return const ListasNbSound.sin(MotivoSinMusica.sinApp);
      final Object? json = r['json'];
      if (json is String) return ListasNbSound.ok(ListaNbSound.desdeJson(json));
      return ListasNbSound.sin(_motivo(r['error'] as String?));
    } on PlatformException {
      return const ListasNbSound.sin(MotivoSinMusica.fallo);
    } on MissingPluginException {
      return const ListasNbSound.sin(MotivoSinMusica.sinApp);
    }
  }

  /// Pide a NB Sound Mobile que reproduzca la lista [id].
  Future<bool> reproducir(String id) async {
    try {
      final Map<Object?, Object?>? r = await _canal
          .invokeMethod<Map<Object?, Object?>>(
            'soundReproducir',
            <String, Object?>{'id': id},
          );
      return r != null && r['error'] == null;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

final Provider<NbSoundMobile> nbSoundMobileProvider = Provider<NbSoundMobile>(
  (Ref ref) => const NbSoundMobile(),
);

final FutureProvider<bool> nbSoundInstaladoProvider = FutureProvider<bool>(
  (Ref ref) => ref.watch(nbSoundMobileProvider).instalado(),
);

/// Si el usuario encendió la música de lectura.
final StreamProvider<bool> musicaDeLecturaProvider = StreamProvider<bool>(
  (Ref ref) => ref
      .watch(databaseProvider)
      .vigilarAjuste(kMusicaDeLectura)
      .map((String? v) => v == '1'),
);

/// Listas de NB Sound Mobile (solo se piden con la función encendida).
final FutureProvider<ListasNbSound> listasNbSoundProvider =
    FutureProvider<ListasNbSound>(
      (Ref ref) => ref.watch(nbSoundMobileProvider).listas(),
    );
