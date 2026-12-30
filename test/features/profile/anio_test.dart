import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/profile/anio.dart';
import 'package:nb_books_mobile/features/profile/anio_imagen.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

Edicion libro(String id, {List<String> autores = const <String>[]}) => Edicion(
  id: id,
  titulo: 'Libro $id',
  tipo: 'epub',
  anadidaEn: '',
  nombres: '[]',
  autores: jsonEncode(autores),
  materias: '[]',
  bytes: 0,
  portada: false,
  origen: 'pc',
);

String _en(double p) => '{"href":"c","locations":{"totalProgression":$p}}';

int _n = 0;
Sesion sesion(
  String libro,
  DateTime inicio,
  int minutos, {
  double hasta = .5,
}) => Sesion(
  id: '${_n++}',
  edicion: libro,
  inicio: inicio.toUtc().toIso8601String(),
  fin: inicio.add(Duration(minutes: minutos)).toUtc().toIso8601String(),
  desde: _en(0),
  hasta: _en(hasta),
  pendiente: false,
);

Anotacion marca(String tipo, DateTime en, String cita) => Anotacion(
  id: '${_n++}',
  edicion: 'a',
  tipo: tipo,
  locator: jsonEncode(<String, Object?>{
    'href': 'c',
    'text': <String, Object?>{'highlight': cita},
  }),
  creadaEn: en.toUtc().toIso8601String(),
  pendiente: false,
);

void main() {
  final List<Edicion> libros = <Edicion>[
    libro('a', autores: <String>['Ana', 'Berta']),
    libro('b', autores: <String>['Berta']),
  ];
  AnioDeLectura calcular({
    int? anio,
    List<Posicion> posiciones = const <Posicion>[],
    List<Anotacion> anotaciones = const <Anotacion>[],
    List<Audiolibro> audiolibros = const <Audiolibro>[],
  }) => calcularAnio(
    audiolibros: audiolibros,
    ediciones: libros,
    posiciones: posiciones,
    anotaciones: anotaciones,
    vocabulario: const <Palabra>[],
    anio: anio,
    ahora: DateTime(2026, 12, 28),
    sesiones: <Sesion>[
      sesion('a', DateTime(2026, 3, 2, 22), 40, hasta: 1),
      // Volver a abrirlo no cambia cuándo se terminó.
      sesion('a', DateTime(2026, 5, 4, 22), 10, hasta: 1),
      sesion('b', DateTime(2026, 12, 31, 23, 30), 60),
      sesion('b', DateTime(2024, 2, 29, 9), 5),
      sesion('ya-no-esta', DateTime(2025, 1, 1), 90),
    ],
  );

  test('los audiolibros terminados cuentan por libro y en su año', () {
    Audiolibro a(String id, String de, String en, {bool fin = true}) =>
        Audiolibro(
          id: id,
          edicion: de,
          titulo: '',
          entero: false,
          voz: '',
          parcial: false,
          duracionMs: 1,
          bytes: 1,
          posicionMs: 1,
          terminado: fin,
          escuchadoEn: en,
          pendiente: false,
        );
    expect(
      calcular(
        audiolibros: <Audiolibro>[
          a('1', 'a', '2026-06-01T12:00:00Z'),
          a('2', 'a', '2026-06-02T12:00:00Z'),
          a('3', 'b', '2026-06-02T12:00:00Z', fin: false),
          a('4', 'b', '2024-06-02T12:00:00Z'),
        ],
      ).escuchados,
      1,
    );
  });

  test('el año más reciente, con sus días, su libro y su autoría', () {
    final AnioDeLectura a = calcular();
    expect(a.anio, 2026);
    expect(a.anios, <int>[2026, 2024]);
    expect(a.dias, hasLength(365));
    // La sesión que cruza la medianoche cuenta el día en que empezó.
    expect((a.minutos, a.diasConLectura, a.libros), (110, 3, 2));
    expect(a.dias.last, 60);
    expect(a.mejorDia!.dia, DateTime(2026, 12, 31));
    expect(a.mejorHora, 23);
    expect(a.conMasTiempo!.edicion.id, 'b');
    expect((a.autor!.nombre, a.autor!.minutos), ('Berta', 110));
    expect(a.terminados.single.edicion.id, 'a');
    expect(a.terminados.single.terminado!.month, 3);
  });

  test('un día que no llega al minuto se ve en el calendario', () {
    final AnioDeLectura a = calcularAnio(
      ediciones: libros,
      posiciones: const <Posicion>[],
      anotaciones: const <Anotacion>[],
      vocabulario: const <Palabra>[],
      sesiones: <Sesion>[
        sesion('a', DateTime(2026, 5, 4, 22), 0),
        sesion('a', DateTime(2026, 5, 5, 22), 30),
      ],
    );
    expect(a.diasConLectura, 2);
    expect(a.dias.where((int m) => m > 0), <int>[1, 30]);
  });

  test('un año bisiesto tiene su 29 de febrero', () {
    final AnioDeLectura a = calcular(anio: 2024);
    expect(a.dias, hasLength(366));
    expect(a.dias[59], 5);
    expect(a.terminados, isEmpty);
    expect(a.mejorDia!.dia, DateTime(2024, 2, 29));
  });

  test('un libro terminado sin sesión cuenta por su posición', () {
    final AnioDeLectura a = calcular(
      posiciones: <Posicion>[
        Posicion(
          edicion: 'b',
          dispositivo: 'pc',
          locator: _en(1),
          actualizadoEn: DateTime(2026, 6, 1, 12).toUtc().toIso8601String(),
          pendiente: false,
        ),
      ],
    );
    expect(a.terminados.map((LibroDelAnio x) => x.edicion.id), <String>[
      'a',
      'b',
    ]);
  });

  test('solo se ofrecen frases que se entienden solas', () {
    final DateTime d = DateTime(2026, 4, 1, 12);
    final AnioDeLectura a = calcular(
      anotaciones: <Anotacion>[
        marca('highlight', d, 'Corta.'),
        marca(
          'underline',
          d,
          'Una frase con  suficientes\npalabras para leerse.',
        ),
        marca(
          'note',
          d,
          'Una nota también larga, que no es un pasaje marcado.',
        ),
        marca(
          'highlight',
          DateTime(2025, 4, 1),
          'De otro año, y bastante larga también.',
        ),
      ],
    );
    expect((a.pasajes, a.notas), (2, 1));
    expect(
      a.frases.single.texto,
      'Una frase con suficientes palabras para leerse.',
    );
    expect(a.frases.single.de, 'Libro a · Ana, Berta');
  });

  test('los niveles se reparten por lo leído, no por el máximo', () {
    // El 1 de enero de 2026 fue jueves.
    final List<Casilla> c = casillasDe(2026, <int>[0, 10, 20, 30, 40, 600]);
    expect(c.first.fila, 3);
    expect(c[4].semana, 1);
    expect(c.map((Casilla x) => x.nivel), <int>[0, 1, 1, 2, 3, 4]);
  });

  test('las portadas llenan el hueco sin pasarse', () {
    for (final int n in <int>[1, 3, 9, 24, 60]) {
      final r = rejillaDePortadas(n, 912, 600);
      expect(
        r.columnas * r.lado + (r.columnas - 1) * 16,
        lessThanOrEqualTo(912),
      );
      expect(
        r.filas * r.lado * 1.5 + (r.filas - 1) * 16,
        lessThanOrEqualTo(600),
      );
    }
  });

  testWidgets('la imagen sale en los dos formatos, a su tamaño', (
    WidgetTester tester,
  ) async {
    final AnioDeLectura a = calcular();
    for (final bool vertical in <bool>[true, false]) {
      final Uint8List png = (await tester.runAsync(
        () => pngDelAnio(
          ContenidoDeImagen(
            titulo: 'Mi 2026 en libros',
            cifra: '1',
            detalle: 'libro terminado',
            datos: <({String valor, String nombre})>[
              (valor: '1 h 50 min', nombre: 'leyendo'),
              (valor: '3', nombre: 'días con lectura'),
            ],
            casillas: casillasDe(a.anio, a.dias),
            portadas: const [],
            frase: (texto: 'Una frase ' * 40, de: 'Libro a'),
          ),
          kNbThemes.first.colors,
          vertical: vertical,
        ),
      ))!;
      final ByteData d = ByteData.sublistView(png);
      expect(png.sublist(1, 4), 'PNG'.codeUnits);
      expect(d.getUint32(16), 1080);
      expect(d.getUint32(20), vertical ? 1920 : 1080);
    }
  });
}
