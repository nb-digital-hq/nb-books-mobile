import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/library/application/estantes.dart';
import 'package:nb_books_mobile/features/library/application/librero.dart';
import 'package:nb_books_mobile/features/library/application/tintas_de_lomo.dart';
import 'package:nb_books_mobile/features/library/presentation/librero.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

Edicion _libro(int i, {String? titulo, int? largo}) => Edicion(
  id: 'e$i',
  titulo: titulo ?? 'Libro $i',
  autores: '["Clara Montiel"]',
  materias: '[]',
  portada: false,
  bytes: 1,
  tipo: 'application/epub+zip',
  origen: 'pc',
  anadidaEn: '',
  nombres: '[]',
  largo: largo,
);

Future<void> _montar(
  WidgetTester tester,
  List<Edicion> libros, {
  double letra = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        avanceProvider.overrideWithValue(const <String, (double, String)>{
          'e1': (0.42, ''),
        }),
      ],
      child: MaterialApp.router(
        theme: NbTheme.build(kNbThemes.first.key),
        builder: (BuildContext context, Widget? hijo) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(letra)),
          child: hijo!,
        ),
        routerConfig: GoRouter(
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              builder: (_, _) => Scaffold(
                body: CustomScrollView(
                  slivers: <Widget>[
                    SliverLibrero(
                      libros: libros,
                      aspecto: const AspectoDelLibrero(),
                    ),
                  ],
                ),
              ),
            ),
            GoRoute(
              path: '/libro/:id',
              builder: (_, GoRouterState s) =>
                  Text('Ficha de ${s.pathParameters['id']}'),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('un libro más largo es más grueso, y sin saberlo es uno medio', () {
    expect(grosorDe(20), 32);
    expect(grosorDe(400), lessThan(grosorDe(900)));
    expect(grosorDe(100000), 80);
    expect(grosorDe(null), grosorDe(0));
  });

  test('los tomos de una serie salen iguales', () {
    final Lomo a = lomoDe(id: 'a', serie: 'Crónicas', largo: 100);
    final Lomo b = lomoDe(id: 'b', serie: 'Crónicas', largo: 100);
    expect((a.alto, a.encuadernacion), (b.alto, b.encuadernacion));
  });

  test('las huellas son las del PC', () {
    // Las da `huella()` de `ui/librero/librero.ts`: mismo lomo en los dos.
    expect(huellaDe(''), 760700053);
    expect(huellaDe('serie:Crónicas'), 3481230064);
  });

  test('ningún libro se pierde ni se desborda al repartir', () {
    for (final double ancho in <double>[240, 340, 700, 1200]) {
      for (final Decoracion d in Decoracion.values) {
        final List<Lomo> lomos = <Lomo>[
          for (int i = 0; i < 83; i++) lomoDe(id: 'x$i', largo: i * 23),
        ];
        final List<Balda> baldas = repartir(lomos, ancho, d);
        int siguiente = 0;
        for (final Balda b in baldas) {
          expect(b.desde, siguiente);
          siguiente = b.hasta;
          double ocupa = b.recostado ? kRecuesto : 0;
          for (final Lomo l in lomos.sublist(b.desde, b.hasta)) {
            ocupa += l.ancho;
          }
          for (final Adorno a in <Adorno>[?b.antes, ...b.despues]) {
            ocupa += a.ancho;
          }
          expect(ocupa, lessThanOrEqualTo(ancho));
        }
        expect(siguiente, lomos.length);
      }
    }
    expect(
      repartir(const <Lomo>[], 340, Decoracion.mixta, minimas: 4).length,
      4,
    );
  });

  test('el aspecto se guarda y lo que no se reconoce vuelve al de partida', () {
    const AspectoDelLibrero a = AspectoDelLibrero(
      Madera.pino,
      Decoracion.plantas,
    );
    expect(AspectoDelLibrero.leer(a.guardado).guardado, a.guardado);
    expect(AspectoDelLibrero.leer(null).guardado, 'nogal:mixta');
    expect(AspectoDelLibrero.leer('oro:nada').guardado, 'nogal:mixta');
  });

  test('el título se lee sobre cualquier color de portada', () {
    Rgb de(Color c) => (c.r * 255, c.g * 255, c.b * 255);
    for (int r = 0; r < 256; r += 51) {
      for (int g = 0; g < 256; g += 51) {
        for (int b = 0; b < 256; b += 51) {
          final Tintas t = tintasDe(
            (r.toDouble(), g.toDouble(), b.toDouble()),
            (b.toDouble(), r.toDouble(), g.toDouble()),
          );
          expect(contraste(de(t.fondo), de(t.titulo)), greaterThan(4.5));
          expect(contraste(de(t.segundo), de(t.enSegundo)), greaterThan(4.5));
        }
      }
    }
    expect(dominantes(Uint8List(16)), isNull);
  });

  testWidgets('un lomo dice qué libro es y lo abre', (
    WidgetTester tester,
  ) async {
    await _montar(tester, <Edicion>[_libro(1), _libro(2)]);
    expect(
      find.bySemanticsLabel(RegExp(r'^Libro 1 · Clara Montiel · 42')),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsLabel('Libro 2 · Clara Montiel'));
    await tester.pumpAndSettle();
    expect(find.text('Ficha de e2'), findsOneWidget);
  });

  testWidgets('con la letra al máximo y títulos larguísimos nada se sale', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _montar(tester, letra: 3, <Edicion>[
      for (int i = 0; i < 60; i++)
        _libro(
          i,
          titulo: 'Un título que no cabe en ningún lomo del mundo ' * (i % 4),
          largo: i * 40,
        ),
    ]);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
