import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/core/di/providers.dart';
import 'package:nb_books_mobile/core/security/secure_store.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/read_on_pc/mando_screen.dart';
import 'package:nb_books_mobile/features/sync/application/sync_controller.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Un PC emparejado que no contesta hasta que la prueba lo dice.
class _SyncSinRespuesta extends SyncController {
  static Completer<PairedPc?> respuesta = Completer<PairedPc?>();

  @override
  EstadoSync build() => const EstadoSync(
    pc: PairedPc(
      deviceToken: 'prueba',
      fingerprint: null,
      host: '127.0.0.1',
      port: 47830,
      nombre: 'PC de prueba',
    ),
  );

  @override
  Future<PairedPc?> pcAlcanzable() => respuesta.future;
}

/// Un canal que la prueba maneja: lo que manda el PC y lo que le llega.
class _Canal extends Fake implements WebSocketChannel {
  final StreamController<dynamic> delPc = StreamController<dynamic>();
  final List<String> ordenes = <String>[];

  @override
  Future<void> get ready async {}

  @override
  Stream<dynamic> get stream => delPc.stream;

  @override
  late final WebSocketSink sink = _Sumidero(ordenes);
}

class _Sumidero extends Fake implements WebSocketSink {
  _Sumidero(this.ordenes);
  final List<String> ordenes;

  @override
  void add(dynamic m) => ordenes.add(
    (jsonDecode(m as String) as Map<String, dynamic>)['tipo'] as String,
  );

  @override
  Future<void> close([int? codigo, String? motivo]) async {}
}

class _SyncConPc extends _SyncSinRespuesta {
  @override
  Future<PairedPc?> pcAlcanzable() async => const PairedPc(
    deviceToken: 'prueba',
    fingerprint: 'huella',
    host: '127.0.0.1',
    port: 47830,
    nombre: 'PC de prueba',
  );
}

/// Los ajustes, en memoria.
class _Preferencias extends Fake implements AppDatabase {
  final Map<String, String> valores = <String, String>{};

  @override
  Future<String?> ajuste(String clave) async => valores[clave];

  @override
  Future<void> fijarAjuste(String clave, String valor) async =>
      valores[clave] = valor;
}

Widget mando([AppDatabase? db]) => ProviderScope(
  overrides: [
    syncProvider.overrideWith(_SyncSinRespuesta.new),
    databaseProvider.overrideWithValue(db ?? _Preferencias()),
  ],
  child: MaterialApp(
    theme: NbTheme.build(kNbThemes.first.key),
    home: const MandoScreen(),
  ),
);

void main() {
  testWidgets('sin PC dice que no hay conexión, y al reintentar lo intenta', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(393, 852);
    await tester.pumpWidget(mando());
    expect(find.text('Conectando con el PC…'), findsOneWidget);

    _SyncSinRespuesta.respuesta.complete(null);
    await tester.pump();
    await tester.pump();
    expect(find.text('Sin conexión con el PC'), findsOneWidget);
    expect(find.text('Conectando con el PC…'), findsNothing);

    _SyncSinRespuesta.respuesta = Completer<PairedPc?>();
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    expect(find.text('Conectando con el PC…'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);

    // Un teléfono pequeño y uno girado: nada se sale ni queda fuera de alcance.
    for (final Size tamano in const <Size>[Size(360, 640), Size(800, 360)]) {
      _SyncSinRespuesta.respuesta = Completer<PairedPc?>()..complete(null);
      tester.view.physicalSize = tamano;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(mando());
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$tamano');
      await tester.ensureVisible(find.text('Seguir aquí'));
      await tester.pump();
      expect(find.text('Seguir aquí').hitTestable(), findsOneWidget);
    }
  });

  testWidgets('las teclas de volumen son del mando solo mientras se ve', (
    WidgetTester tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final List<bool> capturas = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.nbbooks/teclas'),
      (MethodCall c) async {
        capturas.add(c.arguments as bool);
        return null;
      },
    );
    final _Preferencias db = _Preferencias();
    _SyncSinRespuesta.respuesta = Completer<PairedPc?>()..complete(null);
    await tester.pumpWidget(mando(db));
    await tester.pumpAndSettle();
    expect(capturas, <bool>[true]);

    final NavigatorState nav = tester.state(find.byType(Navigator));
    unawaited(
      nav.push(
        MaterialPageRoute<void>(builder: (_) => const Text('El lector')),
      ),
    );
    await tester.pumpAndSettle();
    expect(capturas, <bool>[true, false]);
    nav.pop();
    await tester.pumpAndSettle();
    expect(capturas, <bool>[true, false, true]);

    // Ocupar su sitio, que es lo que hace «Seguir aquí»: no queda debajo.
    unawaited(
      nav.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const Text('El lector')),
      ),
    );
    await tester.pumpAndSettle();
    expect(capturas, <bool>[true, false, true, false]);
    expect(find.byType(MandoScreen, skipOffstage: false), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('quitar la vibración se recuerda', (WidgetTester tester) async {
    final _Preferencias db = _Preferencias();
    _SyncSinRespuesta.respuesta = Completer<PairedPc?>()..complete(null);
    await tester.pumpWidget(mando(db));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quitar la vibración'));
    await tester.pumpAndSettle();
    expect(await db.ajuste(kVibracionDelMando), '0');

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(mando(db));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Activar la vibración'), findsOneWidget);
  });

  testWidgets('tras un corte vuelve solo y sigue donde va el PC', (
    WidgetTester tester,
  ) async {
    final List<_Canal> canales = <_Canal>[];
    bool hayPc = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          syncProvider.overrideWith(_SyncConPc.new),
          databaseProvider.overrideWithValue(_Preferencias()),
          abrirCanalProvider.overrideWithValue((
            Uri url, {
            required String fingerprint,
            required String token,
          }) {
            if (!hayPc) throw Exception('sin PC');
            canales.add(_Canal());
            return canales.last;
          }),
        ],
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: const MandoScreen(abrir: 'libro'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(canales.single.ordenes, <String>['abrir']);
    canales.last.delPc.add(
      jsonEncode(<String, dynamic>{
        'tipo': 'estado',
        'estado': <String, dynamic>{'edicion': 'libro', 'titulo': 'Dracula'},
      }),
    );
    await tester.pump();

    // La pantalla se apagó y el sistema cortó: ni aviso ni botón, y vuelve.
    unawaited(canales.last.delPc.close());
    await tester.pump();
    await tester.pump();
    expect(find.text('Conectando con el PC…'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(canales, hasLength(2));
    expect(find.text('Conectando con el PC…'), findsNothing);
    // No se vuelve a abrir el libro: el PC ya va por otro sitio.
    expect(canales.last.ordenes, isEmpty);

    // Si el PC se cerró de verdad, al final lo dice y se puede reintentar.
    hayPc = false;
    unawaited(canales.last.delPc.close());
    for (int k = 0; k < 10; k++) {
      await tester.pump(const Duration(seconds: 8));
    }
    expect(find.text('Reintentar'), findsOneWidget);
    hayPc = true;
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump();
    expect(canales, hasLength(3));
    expect(find.text('Reintentar'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
