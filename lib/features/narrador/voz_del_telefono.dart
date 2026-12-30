import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';

/// El sintetizador del teléfono. Uno para toda la app: sus avisos llegan por un canal
/// único, y una segunda instancia le quitaría los suyos a la que está leyendo.
final Provider<FlutterTts> ttsProvider = Provider<FlutterTts>(
  (Ref _) => FlutterTts(),
);

String lenguaDe(String? etiqueta) =>
    (etiqueta ?? '').split(RegExp('[-_]')).first.toLowerCase();

@immutable
class VozDelTelefono {
  const VozDelTelefono({
    required this.id,
    required this.locale,
    this.identificador,
  });

  /// El nombre técnico, que es con el que se la pide: `es-es-x-eea-local`.
  final String id;
  final String locale;
  final String? identificador;

  String get lengua => lenguaDe(locale);

  Map<String, String> get pedido => <String, String>{
    'name': id,
    'locale': locale,
    'identifier': ?identificador,
  };
}

/// Las que hablan sin red, por idioma y en un orden que no cambia: así «Voz 2» es siempre
/// la misma.
Future<List<VozDelTelefono>> vocesDelTelefono(FlutterTts tts) async {
  final Object? disponibles = await tts.getVoices;
  if (disponibles is! List<dynamic>) return const <VozDelTelefono>[];
  final bool android = defaultTargetPlatform == TargetPlatform.android;
  return <VozDelTelefono>[
    for (final Map<Object?, Object?> v
        in disponibles.whereType<Map<Object?, Object?>>())
      if (v['name'] case final String nombre)
        if (v['locale'] case final String locale)
          if (!android ||
              (v['network_required'] == '0' &&
                  !'${v['features']}'.contains('notInstalled')))
            VozDelTelefono(
              id: nombre,
              locale: locale,
              identificador: v['identifier'] as String?,
            ),
  ]..sort((VozDelTelefono a, VozDelTelefono b) {
    final int l = a.locale.compareTo(b.locale);
    return l != 0 ? l : a.id.compareTo(b.id);
  });
}

/// A qué ritmo y con qué voz lee el teléfono, por idioma: la elegida para los libros en
/// español no lee los ingleses.
@immutable
class PreferenciaDeVoz {
  const PreferenciaDeVoz({
    this.ritmo = 0.5,
    this.porIdioma = const <String, String>{},
  });

  factory PreferenciaDeVoz.leer(String? guardado) {
    try {
      if (jsonDecode(guardado ?? '') case final Map<String, dynamic> o) {
        final Object? r = o['ritmo'], v = o['voces'];
        return PreferenciaDeVoz(
          ritmo: r is num
              ? r.toDouble().clamp(kRitmoMinimo, kRitmoMaximo)
              : 0.5,
          porIdioma: <String, String>{
            if (v is Map<String, dynamic>)
              for (final MapEntry<String, dynamic> x in v.entries)
                if (x.value case final String id) x.key: id,
          },
        );
      }
    } on FormatException {
      // Un ajuste ilegible no deja a nadie sin voz: vale el de partida.
    }
    return const PreferenciaDeVoz();
  }

  /// Como lo mide el sistema: 0,5 es su velocidad normal.
  final double ritmo;
  final Map<String, String> porIdioma;

  PreferenciaDeVoz con({double? ritmo, Map<String, String>? porIdioma}) =>
      PreferenciaDeVoz(
        ritmo: ritmo ?? this.ritmo,
        porIdioma: porIdioma ?? this.porIdioma,
      );

  String get guardado =>
      jsonEncode(<String, Object>{'ritmo': ritmo, 'voces': porIdioma});

  /// La que le toca a un libro: la elegida para su idioma; si no, la primera de él, y si
  /// el teléfono no lo habla, una del idioma de la app.
  VozDelTelefono? para(String? idioma, List<VozDelTelefono> voces) {
    for (final String l in <String>[
      lenguaDe(idioma),
      localeDe(idiomaActivo).languageCode,
    ]) {
      final Iterable<VozDelTelefono> suyas = voces.where(
        (VozDelTelefono v) => v.lengua == l,
      );
      if (suyas.isEmpty) continue;
      return suyas.firstWhere(
        (VozDelTelefono v) => v.id == porIdioma[l],
        orElse: () => suyas.first,
      );
    }
    return voces.firstOrNull;
  }
}

const double kRitmoMinimo = 0.25;
const double kRitmoMaximo = 0.75;
const String kVozDelTelefono = 'voz_del_telefono';

final StreamProvider<PreferenciaDeVoz> preferenciaDeVozProvider =
    StreamProvider<PreferenciaDeVoz>(
      (Ref ref) => ref
          .watch(databaseProvider)
          .vigilarAjuste(kVozDelTelefono)
          .map(PreferenciaDeVoz.leer),
    );
