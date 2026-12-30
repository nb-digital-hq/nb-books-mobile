import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/core/di/providers.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/study/hoy.dart';
import 'package:nb_books_mobile/features/study/practica.dart';
import 'package:nb_books_mobile/features/study/retos_screen.dart';
import 'package:nb_books_mobile/features/study/sesion_screen.dart';
import 'package:nb_books_mobile/features/study/tarjeta_editor.dart';
import 'package:nb_books_mobile/features/sync/application/sync_controller.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

class _SinPc extends SyncController {
  @override
  EstadoSync build() => const EstadoSync();

  @override
  Future<void> sincronizar({bool avisar = false}) async {}
}

const Reto _reto = Reto(
  clase: 'completar',
  texto: 'La _____ guarda más de lo que cuenta.',
  termino: null,
  opciones: <String>['casa', 'mesa', 'lluvia', 'noche'],
  correcta: 0,
  titulo: 'Un libro',
  edicion: null,
  locator: null,
);

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> abrir(
    WidgetTester tester,
    Widget pantalla, {
    List<Reto> retos = const <Reto>[],
  }) async {
    // Un teléfono estrecho: lo que quepa aquí cabe en los demás.
    tester.view
      ..physicalSize = const Size(360, 740)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          syncProvider.overrideWith(_SinPc.new),
          retosProvider.overrideWith((Ref ref) async => retos),
        ],
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: Scaffold(body: pantalla),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// Suelta la pantalla: sus consultas dejan temporizadores de un instante.
  Future<void> cerrar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  }

  Future<void> libro() => db
      .into(db.ediciones)
      .insert(
        EdicionesCompanion.insert(
          id: 'e',
          titulo: 'Un libro',
          tipo: 'application/epub+zip',
          anadidaEn: '2026-01-01T00:00:00Z',
          origen: const Value<String>('telefono'),
        ),
      );

  Future<void> tarjeta(String id, {String? opciones}) => db.guardarTarjeta(
    id: id,
    edicion: 'e',
    anverso: '¿Pregunta $id?',
    reverso: 'Respuesta $id',
    opciones: opciones,
  );

  testWidgets('Hoy invita a escribir la primera, y luego dice qué toca', (
    WidgetTester tester,
  ) async {
    await abrir(tester, const HoyEnEstudio());
    expect(find.text('Todavía no tienes tarjetas'), findsOneWidget);
    expect(find.text('Empezar'), findsNothing);
    await libro();
    await tarjeta('a');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Una tarjeta para repasar'), findsOneWidget);
    expect(find.text('Empezar'), findsOneWidget);
    expect(find.text('Lo que llevas'), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('los retos se ofrecen solo si los hay', (
    WidgetTester tester,
  ) async {
    await abrir(tester, const HoyEnEstudio(), retos: const <Reto>[_reto]);
    expect(find.text('Practicar'), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('una tarjeta con opciones se contesta eligiendo', (
    WidgetTester tester,
  ) async {
    await libro();
    await tarjeta(
      'a',
      opciones: '{"options":["uno","dos","tres"],"correct":1}',
    );
    await abrir(tester, const SesionScreen());
    expect(find.text('1 de 1'), findsOneWidget);
    expect(find.text('Ver la respuesta'), findsNothing);
    await tester.tap(find.text('uno'));
    await tester.pump();
    expect(find.text('Era la que está marcada.'), findsOneWidget);
    expect(find.text('Respuesta a'), findsOneWidget);
    for (final String nota in <String>[
      'Otra vez',
      'Difícil',
      'Bien',
      'Fácil',
    ]) {
      expect(find.text(nota), findsOneWidget);
    }
    await cerrar(tester);
  });

  testWidgets('una tanda de retos termina diciendo cuántos se reconocieron', (
    WidgetTester tester,
  ) async {
    await abrir(
      tester,
      // Como al entrar desde Hoy, con la tanda ya pedida.
      Consumer(
        builder: (BuildContext context, WidgetRef ref, _) =>
            ref.watch(retosProvider).hasValue
            ? const RetosScreen()
            : const SizedBox.shrink(),
      ),
      retos: const <Reto>[_reto],
    );
    expect(find.text('¿Qué palabra falta?'), findsOneWidget);
    await tester.tap(find.text('casa'));
    await tester.pump();
    expect(find.text('Eso es.'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await tester.pump();
    expect(find.text('Reconociste 1 de 1.'), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('el editor explica qué falta y guarda con la cita puesta', (
    WidgetTester tester,
  ) async {
    await libro();
    await abrir(
      tester,
      const TarjetaEditor(
        pasaje: (
          edicion: 'e',
          cita: 'Una frase del libro.',
          locator: <String, dynamic>{'href': 'c'},
        ),
      ),
    );
    expect(find.text('Una frase del libro.'), findsOneWidget);
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pump();
    expect(find.text('Escribe la pregunta y la respuesta.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '¿De quién es?');
    await tester.ensureVisible(find.text('Guardar y crear otra'));
    await tester.tap(find.text('Guardar y crear otra'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    final Tarjeta t = (await db.select(db.tarjetas).get()).single;
    expect(
      (t.anverso, t.reverso, t.clase, t.locator, t.pendiente),
      (
        '¿De quién es?',
        'Una frase del libro.',
        'propia',
        '{"href":"c"}',
        false,
      ),
    );
    await cerrar(tester);
  });
}
