import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import 'elenco.dart';

/// Las de este teléfono: a qué lado va el libro lo decide la pantalla.
const List<String> kColocaciones = <String>['derecha', 'completa', 'cuadro'];

/// Cómo quiere cada quien al narrador en pantalla. Se guarda con la misma forma que en
/// NB Books (`narrator_stage`): lo que no se reconozca vuelve al valor de partida.
class Escenario {
  const Escenario({
    this.visible = false,
    this.colocacion = 'derecha',
    this.esquina = 'abajo-derecha',
    this.tamano = 'mediano',
    this.quien = 'ines',
    this.retoque = const <String, Object>{},
    this.sala = 'biblioteca',
    this.asiento = 'sillon',
    this.globo = true,
  });

  factory Escenario.leer(String? guardado) {
    Map<String, dynamic> o = <String, dynamic>{};
    try {
      final Object? v = jsonDecode(guardado ?? '{}');
      if (v is Map<String, dynamic>) {
        o = v;
      }
    } on FormatException {
      // Un ajuste ilegible no deja a nadie sin leer: vale el de partida.
    }
    String de(String clave, Iterable<String> lista, String si) =>
        lista.contains(o[clave]) ? o[clave] as String : si;
    final Object? r = o['retoque'];
    return Escenario(
      visible: o['visible'] == true,
      colocacion: de('colocacion', kColocaciones, 'derecha'),
      esquina: de('esquina', kEsquinas, 'abajo-derecha'),
      tamano: de('tamano', kTamanos, 'mediano'),
      quien: de('quien', kElenco.keys, 'ines'),
      retoque: <String, Object>{
        if (r is Map<String, dynamic>)
          for (final MapEntry<String, dynamic> x in r.entries)
            if (_vale(x.key, x.value)) x.key: x.value as Object,
      },
      sala: de('sala', kSalas, 'biblioteca'),
      asiento: de('asiento', kAsientos, 'sillon'),
      globo: o['globo'] != false,
    );
  }

  static bool _vale(String clave, Object? v) => switch (clave) {
    'piel' => kPieles.contains(v),
    'pelo' => kPelos.contains(v),
    'arriba' => kRopas.contains(v),
    'peinado' => v is int && v >= 0 && v < kPeinados,
    'prenda' => v is int && v >= 0 && v < kPrendas,
    'gafas' => v is int && v >= 0 && v < kGafas,
    _ => false,
  };

  final bool visible;

  /// En el lector: `completa`, toda la pantalla; `cuadro`, en una esquina con el texto
  /// alrededor; y si no, se la reparte con el libro.
  final String colocacion;

  /// En cuál de las cuatro va el `cuadro`, y cuánto ocupa.
  final String esquina;
  final String tamano;

  bool get completa => colocacion == 'completa';
  bool get enEsquina => colocacion == 'cuadro';

  final String quien;

  /// Lo cambiado de su aspecto.
  final Map<String, Object> retoque;
  final String sala;
  final String asiento;

  /// El globo con lo que va leyendo.
  final bool globo;

  /// Cómo es ahora mismo en eso, con lo cambiado puesto.
  Object rasgo(String clave) => retoque[clave] ?? kElenco[quien]![clave]!;

  Escenario con({
    bool? visible,
    String? colocacion,
    String? esquina,
    String? tamano,
    String? quien,
    Map<String, Object>? retoque,
    String? sala,
    String? asiento,
    bool? globo,
  }) => Escenario(
    visible: visible ?? this.visible,
    colocacion: colocacion ?? this.colocacion,
    esquina: esquina ?? this.esquina,
    tamano: tamano ?? this.tamano,
    quien: quien ?? this.quien,
    // Otro personaje llega como es.
    retoque: retoque ?? (quien == null ? this.retoque : <String, Object>{}),
    sala: sala ?? this.sala,
    asiento: asiento ?? this.asiento,
    globo: globo ?? this.globo,
  );

  String get guardado => jsonEncode(<String, Object>{
    'visible': visible,
    'colocacion': colocacion,
    'esquina': esquina,
    'tamano': tamano,
    'quien': quien,
    'retoque': retoque,
    'sala': sala,
    'asiento': asiento,
    'globo': globo,
  });
}

const String kEscenario = 'narrador_en_pantalla';

final StreamProvider<Escenario> escenarioProvider = StreamProvider<Escenario>(
  (Ref ref) =>
      ref.watch(databaseProvider).vigilarAjuste(kEscenario).map(Escenario.leer),
);
