import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/study/practica.dart';

Tarjeta tarjeta(
  String id, {
  String vence = '2026-01-01T00:00:00Z',
  String? repasada,
  int intervalo = 0,
  String clase = 'generada',
  String tipo = 'flashcard',
  String? opciones,
}) => Tarjeta(
  id: id,
  edicion: 'e',
  tipo: tipo,
  anverso: 'Pregunta $id',
  reverso: 'Respuesta $id',
  opciones: opciones,
  base: '{}',
  repeticiones: 0,
  intervaloDias: intervalo,
  facilidad: 2.5,
  venceEn: vence,
  repasadaEn: repasada,
  clase: clase,
  borrada: false,
  pendiente: false,
);

Edicion libro(String id, String titulo, {String? ruta}) => Edicion(
  id: id,
  titulo: titulo,
  tipo: 'epub',
  anadidaEn: '',
  nombres: '[]',
  autores: '[]',
  materias: '[]',
  bytes: 0,
  portada: false,
  origen: 'pc',
  ruta: ruta,
);

void main() {
  test('lo que no se recuerda vuelve al final y no se cuenta dos veces', () {
    SesionDeRepaso s = SesionDeRepaso.empezar(<Tarjeta>[
      tarjeta('a'),
      tarjeta('b'),
    ]);
    s = s.responder('again');
    expect(s.cola.map((Turno t) => t.tarjeta.id), <String>['b', 'a']);
    expect(s.cola.last.repite, isTrue);
    s = s.responder('good');
    expect((s.respondidas, s.recordadas), (2, 1));
    s = s.responder('again');
    expect(s.cola, hasLength(1));
    s = s.responder('good');
    expect(s.cola, isEmpty);
    expect((s.total, s.respondidas, s.recordadas), (2, 2, 1));
  });

  test('el progreso reparte las tarjetas y junta lo atrasado en hoy', () {
    final DateTime hoy = DateTime(2026, 12, 28, 10);
    String en(int dias) =>
        DateTime(2026, 12, 28 + dias, 9).toUtc().toIso8601String();
    final Progreso p = calcularProgreso(
      ahora: hoy,
      tarjetas: <Tarjeta>[
        tarjeta('nueva', vence: en(-9)),
        tarjeta('corta', vence: en(1), repasada: en(-1), intervalo: 20),
        tarjeta('sabida', vence: en(30), repasada: en(-1), intervalo: 21),
      ],
      repasos: <Repaso>[
        for (final (int i, int dia, String nota) in <(int, int, String)>[
          (1, 0, 'good'),
          (2, 0, 'again'),
          (3, -27, 'easy'),
          (4, -28, 'easy'),
        ])
          Repaso(
            id: '$i',
            tarjeta: 'corta',
            calificacion: nota,
            repasadoEn: en(dia),
            pendiente: false,
          ),
      ],
    );
    expect((p.nuevas, p.aprendiendo, p.sabidas, p.total), (1, 1, 1, 3));
    expect(p.dias, hasLength(kDiasDeProgreso));
    expect((p.dias.last.repasos, p.dias.last.recordados), (2, 1));
    // El de hace 28 días queda fuera de las cuatro semanas.
    expect((p.repasos, p.recordados), (3, 2));
    expect(p.porVenir.map((DiaPorVenir d) => d.tarjetas), <int>[
      1,
      1,
      0,
      0,
      0,
      0,
      0,
    ]);
  });

  test('una tarjeta propia se revisa con las reglas del PC', () {
    expect(revisarTarjeta('p', 'r', null, 0), isNull);
    expect(revisarTarjeta('', 'r', null, 0), FalloDeTarjeta.faltanCampos);
    expect(revisarTarjeta('p', ' ', null, 0), FalloDeTarjeta.faltanCampos);
    expect(
      revisarTarjeta('¿Olvidó?', 'olvido', null, 0),
      FalloDeTarjeta.seContesta,
    );
    // Con opciones la explicación es opcional y la cuarta puede faltar.
    expect(revisarTarjeta('p', '', <String>['a', 'b', 'c', ''], 0), isNull);
    expect(
      revisarTarjeta('p', '', <String>['a', 'b', '', ''], 0),
      FalloDeTarjeta.faltanOpciones,
    );
    expect(
      revisarTarjeta('p', '', <String>['a', 'á', 'c', ''], 0),
      FalloDeTarjeta.faltanOpciones,
    );
    expect(
      revisarTarjeta('p', '', <String>['a', 'b', 'c', ''], 3),
      FalloDeTarjeta.faltanOpciones,
    );
  });

  test('las opciones ilegibles dejan la tarjeta de pregunta y respuesta', () {
    expect(
      opcionesDe(
        tarjeta('a', opciones: '{"options":["x","y","z"],"correct":1}'),
      )?.correcta,
      1,
    );
    expect(
      opcionesDe(tarjeta('a', opciones: '{"options":["x"],"correct":4}')),
      isNull,
    );
    expect(opcionesDe(tarjeta('a', opciones: 'no')), isNull);
  });

  test('a los retos solo va lo marcado, y un libro repetido va una vez', () {
    Anotacion marca(String id, String edicion, String tipo, {String? cita}) =>
        Anotacion(
          id: id,
          edicion: edicion,
          tipo: tipo,
          locator: jsonEncode(<String, Object?>{
            'href': 'c',
            if (cita != null) 'text': <String, Object?>{'highlight': cita},
          }),
          creadaEn: '2026-01-01T00:00:00Z',
          pendiente: false,
        );
    final Map<String, Object?> e = entradaDeRetos(
      ediciones: <Edicion>[
        libro('1', 'El faro', ruta: '/x'),
        libro('2', 'El Faro'),
        libro('3', 'Sin abrir'),
        libro('e', 'Con palabras'),
      ],
      anotaciones: <Anotacion>[
        marca('a', '1', 'highlight', cita: 'Una frase.'),
        marca('b', '2', 'bookmark'),
        marca('c', '1', 'ink'),
        marca('d', 'otra', 'highlight', cita: 'De un libro que ya no está.'),
      ],
      sesiones: const <Sesion>[],
      tarjetas: <Tarjeta>[
        tarjeta('v', clase: 'vocabulario'),
        tarjeta('g'),
      ],
    );
    final List<Object?> pasajes = e['pasajes']! as List<Object?>;
    expect(pasajes, hasLength(1));
    expect((pasajes.single! as Map<String, Object?>)['archivo'], '1');
    expect(e['titulos'], hasLength(1));
    expect(e['definiciones'], hasLength(1));
  });
}
