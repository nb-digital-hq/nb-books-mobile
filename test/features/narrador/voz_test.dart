import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/core/di/providers.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/narrador/ajustes_de_voz.dart';
import 'package:nb_books_mobile/features/narrador/escenario.dart';
import 'package:nb_books_mobile/features/narrador/narrador_en_esquina.dart';
import 'package:nb_books_mobile/features/narrador/voz_del_telefono.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

const List<Map<String, String>> _delSistema = <Map<String, String>>[
  <String, String>{
    'name': 'es-us-x-esd-local',
    'locale': 'es-US',
    'network_required': '0',
  },
  <String, String>{
    'name': 'es-es-x-eea-local',
    'locale': 'es-ES',
    'network_required': '0',
  },
  <String, String>{
    'name': 'es-es-x-eea-network',
    'locale': 'es-ES',
    'network_required': '1',
  },
  <String, String>{
    'name': 'es-es-x-eec-local',
    'locale': 'es-ES',
    'network_required': '0',
    'features': 'notInstalled',
  },
  <String, String>{
    'name': 'en-gb-x-gba-local',
    'locale': 'en-GB',
    'network_required': '0',
  },
];

void main() {
  const MethodChannel canal = MethodChannel('flutter_tts');

  test('cada idioma recuerda su voz, y la de otro no la pisa', () {
    const List<VozDelTelefono> voces = <VozDelTelefono>[
      VozDelTelefono(id: 'en1', locale: 'en-GB'),
      VozDelTelefono(id: 'es1', locale: 'es-ES'),
      VozDelTelefono(id: 'es2', locale: 'es-US'),
    ];
    final PreferenciaDeVoz p = PreferenciaDeVoz.leer(
      const PreferenciaDeVoz(
        ritmo: 0.6,
        porIdioma: <String, String>{'es': 'es2'},
      ).guardado,
    );
    expect(p.ritmo, 0.6);
    expect(p.para('es-MX', voces)?.id, 'es2');
    expect(p.para('en', voces)?.id, 'en1');
    expect(p.para('ja', voces)?.id, 'es2');
    expect(PreferenciaDeVoz.leer('no es json').ritmo, 0.5);
    expect(PreferenciaDeVoz.leer('{"ritmo":9}').ritmo, kRitmoMaximo);
  });

  testWidgets('las voces se oyen antes de elegir, y elegir también suena', (
    WidgetTester tester,
  ) async {
    final List<MethodCall> pedidos = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (
      MethodCall m,
    ) async {
      pedidos.add(m);
      return m.method == 'getVoices' ? _delSistema : 1;
    });
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    int callado = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AjustesDeVoz(
                idioma: 'es-ES',
                alOir: () async => callado++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Sin las de red ni las que no están descargadas, y sin nombres técnicos.
    expect(find.text('Oír'), findsNWidgets(2));
    expect(find.textContaining('local'), findsNothing);
    expect(find.text('España'), findsOneWidget);
    expect(find.text('Estados Unidos'), findsOneWidget);

    await tester.tap(find.text('Oír').first);
    await tester.pumpAndSettle();
    expect(callado, 1);
    expect(pedidos.where((MethodCall m) => m.method == 'speak').length, 1);
    expect(await db.ajuste(kVozDelTelefono), isNull);

    await tester.tap(find.text('Estados Unidos'));
    await tester.pumpAndSettle();
    expect(
      (jsonDecode((await db.ajuste(kVozDelTelefono))!)
          as Map<String, dynamic>)['voces'],
      <String, dynamic>{'es': 'es-us-x-esd-local'},
    );
    expect(
      (pedidos.lastWhere((MethodCall m) => m.method == 'setVoice').arguments
          as Map<Object?, Object?>)['name'],
      'es-us-x-esd-local',
    );
    expect(pedidos.where((MethodCall m) => m.method == 'speak').length, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('en una esquina se arrastra y se queda en la más cercana', (
    WidgetTester tester,
  ) async {
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    const Escenario e = Escenario(visible: true, colocacion: 'cuadro');
    const Size medida = Size(160, 170);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: const Scaffold(
            body: NarradorEnEsquina(
              escenario: e,
              medida: medida,
              narrador: ColoredBox(key: Key('quien'), color: Color(0xff225588)),
              parar: SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    final Rect r = tester.getRect(find.byKey(const Key('quien')));
    final Size pantalla = tester.getSize(find.byType(Scaffold));
    expect(r.bottomRight, Offset(pantalla.width - 10, pantalla.height - 10));
    await tester.drag(
      find.byKey(const Key('quien')),
      Offset(-pantalla.width * 0.7, -pantalla.height * 0.7),
    );
    await tester.pumpAndSettle();
    expect(
      Escenario.leer(await db.ajuste(kEscenario)).esquina,
      'arriba-izquierda',
    );
    // El cuadro nunca se come la pantalla del teléfono.
    expect(medidaDelCuadro(const Size(393, 851), e).width, lessThan(393 / 2));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
