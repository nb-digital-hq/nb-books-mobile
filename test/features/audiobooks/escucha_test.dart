import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/core/di/providers.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/audiobooks/altavoz.dart';
import 'package:nb_books_mobile/features/audiobooks/audiolibros_screen.dart';
import 'package:nb_books_mobile/features/audiobooks/escucha.dart';
import 'package:nb_books_mobile/features/audiobooks/escucha_screen.dart';
import 'package:nb_books_mobile/features/sync/application/sync_controller.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

import '../../support/altavoz_falso.dart';

class _SinPc extends SyncController {
  @override
  EstadoSync build() => const EstadoSync();
  @override
  Future<void> sincronizar({bool avisar = false}) async {}
}

/// Tres capítulos de un minuto; una frase cada cinco segundos y un párrafo cada tres.
final String _detalle = jsonEncode(<String, dynamic>{
  'capitulos': <dynamic>[
    for (int i = 0; i < 3; i++)
      <String, dynamic>{
        'titulo': 'Capítulo ${i + 1}',
        'desde_ms': i * 60000,
        'hasta_ms': (i + 1) * 60000,
      },
  ],
  'frases': <dynamic>[
    for (int i = 0; i < 36; i++)
      <dynamic>[
        i * 5000,
        (i + 1) * 5000,
        'Esta es la frase número $i, que se lee con calma.',
        i % 3 == 0,
      ],
  ],
  'marcas': <dynamic>[],
});

void main() {
  late AppDatabase db;
  late AltavozFalso altavoz;
  late Directory dir;
  late ProviderContainer caja;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    altavoz = AltavozFalso();
    dir = Directory.systemTemp.createTempSync('nb-escucha');
    caja = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        documentosProvider.overrideWithValue(dir),
        altavozProvider.overrideWithValue(altavoz),
        syncProvider.overrideWith(_SinPc.new),
      ],
    );
  });
  tearDown(() async {
    caja.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<Audiolibro> uno({
    String id = 'a1',
    int posicion = 0,
    bool terminado = false,
    bool aqui = true,
  }) async {
    final File f = File('${dir.path}/$id')..writeAsStringSync('x');
    await db
        .into(db.audiolibros)
        .insert(
          AudiolibrosCompanion.insert(
            id: id,
            edicion: 'e',
            titulo: 'Un libro de título bastante largo para un teléfono',
            entero: true,
            duracionMs: 180000,
            bytes: 5000000,
            posicionMs: Value<int>(posicion),
            terminado: Value<bool>(terminado),
            escuchadoEn: Value<String?>(
              posicion > 0 ? '2026-12-28T00:00:00Z' : null,
            ),
            detalle: Value<String?>(_detalle),
            ruta: Value<String?>(aqui ? f.path : null),
          ),
        );
    return (db.select(
      db.audiolibros,
    )..where(($AudiolibrosTable a) => a.id.equals(id))).getSingle();
  }

  Future<Audiolibro> guardado() async =>
      (await db.select(db.audiolibros).get()).first;

  test('sigue donde se dejó, apunta y al terminar lo dice', () async {
    final EscuchaController c = caja.read(escuchaProvider.notifier);
    expect(await c.abrir(await uno(posicion: 30000)), isTrue);
    expect((altavoz.ms, altavoz.sonando), (30000, true));

    altavoz.avanzar(35000);
    await pumpEventQueue();
    expect((await guardado()).posicionMs, 30000);
    altavoz.avanzar(41000);
    await pumpEventQueue();
    expect((await guardado()).posicionMs, 41000);

    altavoz.avanzar(180000, terminado: true);
    await pumpEventQueue();
    expect((await guardado()).terminado, isTrue);
    expect(caja.read(escuchaProvider)!.sonando, isFalse);
    // Darle otra vez, ya acabado, empieza de nuevo.
    await c.reproducir();
    expect(caja.read(escuchaProvider)!.ms, 0);
  });

  test('se cierra si se quita del teléfono o desaparece del PC', () async {
    final EscuchaController c = caja.read(escuchaProvider.notifier);
    expect(await c.abrir(await uno()), isTrue);
    await pumpEventQueue();
    expect(caja.read(escuchaProvider), isNotNull);
    await caja.read(audiolibrosRepositoryProvider).quitarDescarga('a1');
    await pumpEventQueue();
    expect((caja.read(escuchaProvider), altavoz.sonando), (null, false));

    expect(await c.abrir(await uno(id: 'a2')), isTrue);
    await (db.delete(
      db.audiolibros,
    )..where(($AudiolibrosTable a) => a.id.equals('a2'))).go();
    await pumpEventQueue();
    expect((caja.read(escuchaProvider), altavoz.sonando), (null, false));
  });

  test('uno terminado empieza de nuevo y uno sin archivo no se abre', () async {
    final EscuchaController c = caja.read(escuchaProvider.notifier);
    expect(await c.abrir(await uno(posicion: 179000, terminado: true)), isTrue);
    expect(altavoz.ms, 0);
    expect(await c.abrir(await uno(id: 'a2', aqui: false)), isFalse);
    expect(caja.read(escuchaProvider), isNull);
    expect(altavoz.abierto, isFalse);
  });

  test('los botones del sistema mueven, y el capítulo se anuncia', () async {
    final EscuchaController c = caja.read(escuchaProvider.notifier);
    await c.abrir(await uno(posicion: 50000));
    altavoz.botones.add(MandoDelSistema.adelante);
    expect(altavoz.ms, 80000);
    expect(altavoz.fichas.last.capitulo, 'Capítulo 2');
    altavoz.botones.add(MandoDelSistema.capituloSiguiente);
    expect(altavoz.ms, 120000);
    altavoz.botones.add(MandoDelSistema.atras);
    expect(altavoz.ms, 105000);
    await c.irA(-9);
    expect(altavoz.ms, 0);
  });

  test('la velocidad se recuerda', () async {
    final EscuchaController c = caja.read(escuchaProvider.notifier);
    await c.abrir(await uno());
    await c.fijarVelocidad(1.25);
    await c.cerrar();
    await c.abrir(await guardado());
    expect(altavoz.ritmo, 1.25);
    expect(caja.read(escuchaProvider)!.velocidad, 1.25);
  });

  test('se duerme bajando la voz, y al volver suena entera', () async {
    final EscuchaController c = caja.read(escuchaProvider.notifier);
    await c.abrir(await uno());
    c.dormirAlAcabarElCapitulo();
    // Saltar a otro capítulo no cambia cuál se pidió.
    altavoz.avanzar(54000);
    expect(altavoz.nivel, 0.5);
    altavoz.niveles.clear();
    altavoz.avanzar(60000);
    await pumpEventQueue();
    expect(altavoz.sonando, isFalse);
    // Recupera el volumen ya callada, no antes.
    expect(altavoz.niveles, <(double, bool)>[(1, false)]);
    expect(caja.read(escuchaProvider)!.sueno, isNull);

    DateTime hora = DateTime(2026);
    c.ahora = () => hora;
    await c.reproducir();
    c.dormirEn(10);
    expect(caja.read(escuchaProvider)!.quedaDeSuenoMs, 600000);
    hora = hora.add(const Duration(minutes: 10));
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(altavoz.sonando, isFalse);
  });

  Future<void> abrir(WidgetTester tester, Widget pantalla) async {
    tester.view
      ..physicalSize = const Size(360, 740)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: caja,
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: Scaffold(body: pantalla),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// Lo que dura un desplazamiento, sin esperar a que nada se mueva: una animación
  /// sin fin tiene que verse como un fallo y no como una espera.
  Future<void> asentar(WidgetTester tester) async {
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.binding.hasScheduledFrame, isFalse);
  }

  /// Suelta la pantalla y deja acabar lo que se estaba guardando, que cruza del tiempo
  /// simulado de la prueba al de verdad.
  Future<void> cerrar(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    for (int i = 0; i < 5; i++) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  testWidgets('la estantería dice qué hay, qué falta y qué está aquí', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await uno(posicion: 60000);
      await uno(id: 'a2', aqui: false);
    });
    await abrir(tester, const AudiolibrosScreen());
    expect(find.text('Continuar'), findsOneWidget);
    expect(find.text('Quedan 2 min'), findsWidgets);
    expect(find.byTooltip('Descargar'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cerrar(tester);
  });

  testWidgets('sin ninguno, explica de dónde salen', (
    WidgetTester tester,
  ) async {
    await abrir(tester, const AudiolibrosScreen());
    expect(find.text('Conectar el PC'), findsOneWidget);
    await cerrar(tester);
  });

  testWidgets('el texto sigue a la voz y tocar una frase lleva a ella', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(
      () async => caja.read(escuchaProvider.notifier).abrir(await uno()),
    );
    await abrir(tester, const EscuchaScreen());
    expect(find.textContaining('número 0,'), findsOneWidget);
    expect(find.text('Volver a lo que suena'), findsNothing);

    // Muy lejos de lo pintado: se vuelve a pintar alrededor.
    altavoz.avanzar(152000);
    await asentar(tester);
    expect(find.textContaining('número 30,').hitTestable(), findsOneWidget);

    // La persona mira otra parte: deja de perseguirla hasta que lo pide.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 260));
    await asentar(tester);
    expect(find.text('Volver a lo que suena'), findsOneWidget);
    await tester.tap(find.text('Volver a lo que suena'));
    await asentar(tester);
    expect(find.text('Volver a lo que suena'), findsNothing);
    expect(find.textContaining('número 30,').hitTestable(), findsOneWidget);

    await tester.tapOnText(find.textRange.ofSubstring('número 31,'));
    await tester.pump();
    expect(altavoz.ms, 155000);
    expect(tester.takeException(), isNull);
    await asentar(tester);
    await cerrar(tester);
  });

  testWidgets('la barra pausa, sigue y se cierra', (WidgetTester tester) async {
    await tester.runAsync(
      () async => caja.read(escuchaProvider.notifier).abrir(await uno()),
    );
    await abrir(tester, const BarraDeEscucha());
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump();
    expect(altavoz.sonando, isFalse);
    await tester.tap(find.byTooltip('Reproducir'));
    await tester.pump();
    expect(altavoz.sonando, isTrue);
    await tester.tap(find.byTooltip('Cerrar el audiolibro'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byTooltip('Pausar'), findsNothing);
    expect(altavoz.abierto, isFalse);
    await cerrar(tester);
  });

  testWidgets('la barra lleva la portada del libro, y sin ella la sustituta', (
    WidgetTester tester,
  ) async {
    // Un PNG de un píxel: basta para saber de dónde sale la imagen.
    final String portada = '${dir.path}/portada.png';
    File(portada).writeAsBytesSync(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      ),
    );
    final Finder imagen = find.descendant(
      of: find.byType(BarraDeEscucha),
      matching: find.byType(Image),
    );
    for (final String? ruta in <String?>[portada, null]) {
      await tester.runAsync(() async {
        await db
            .into(db.ediciones)
            .insertOnConflictUpdate(
              EdicionesCompanion.insert(
                id: 'e',
                titulo: 'Un libro',
                tipo: 'application/epub+zip',
                anadidaEn: '2026-01-01T00:00:00Z',
                rutaPortada: Value<String?>(ruta),
              ),
            );
        await caja
            .read(escuchaProvider.notifier)
            .abrir(await uno(id: ruta == null ? 'sin' : 'con'));
      });
      await abrir(tester, const BarraDeEscucha());
      if (ruta == null) {
        expect(imagen, findsNothing);
      } else {
        final ResizeImage r = tester.widget<Image>(imagen).image as ResizeImage;
        expect((r.imageProvider as FileImage).file.path, portada);
      }
    }
    await cerrar(tester);
  });
}
