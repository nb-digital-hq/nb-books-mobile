import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/core/di/providers.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/reader/presentation/lector_screen.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

void main() {
  testWidgets('cerrar un libro sin haber usado la voz no falla', (
    WidgetTester tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (_) async => 1,
    );
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    Widget app(Widget hijo) => ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(theme: NbTheme.build(kNbThemes.first.key), home: hijo),
    );
    await tester.pumpWidget(app(const LectorScreen(edicionId: 'no-esta')));
    await tester.pump();
    // Al quitar el lector se apunta la sesión y se avisa al PC: si algo falla
    // aquí, se pierden las dos cosas.
    await tester.pumpWidget(app(const SizedBox()));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
    // La base cierra sus consultas al desmontar: se le deja un momento.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('un marcador no se repite en el mismo sitio', () async {
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    Map<String, dynamic> en(int caracter) => <String, dynamic>{
      'href': 'uno.xhtml',
      'mediaType': 'application/xhtml+xml',
      'locations': <String, dynamic>{
        'fragments': <String>['#char=$caracter'],
      },
    };
    await db.anotar(
      AnotacionesCompanion.insert(
        id: 'm1',
        edicion: 'e1',
        tipo: 'bookmark',
        locator: jsonEncode(en(10)),
        creadaEn: '2026-12-29T00:00:00Z',
      ),
    );
    expect(await db.hayMarcadorEn('e1', en(10)), isTrue);
    expect(await db.hayMarcadorEn('e1', en(11)), isFalse);
    expect(await db.hayMarcadorEn('e2', en(10)), isFalse);
    await (db.update(db.anotaciones)).write(
      const AnotacionesCompanion(
        bajaEn: Value<String?>('2026-12-29T01:00:00Z'),
      ),
    );
    expect(await db.hayMarcadorEn('e1', en(10)), isFalse);
  });
}
