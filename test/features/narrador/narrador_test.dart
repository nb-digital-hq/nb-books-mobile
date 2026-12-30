import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/core/di/providers.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/narrador/ajustes_del_narrador.dart';
import 'package:nb_books_mobile/features/narrador/elenco.dart';
import 'package:nb_books_mobile/features/narrador/escenario.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

void main() {
  test('se guarda como en el PC y vuelve igual', () {
    final Escenario e = const Escenario().con(
      visible: true,
      colocacion: 'cuadro',
      esquina: 'arriba-izquierda',
      tamano: 'grande',
      sala: 'cafe',
      retoque: <String, Object>{'peinado': 4, 'piel': kPieles.last},
    );
    final Map<String, dynamic> o =
        jsonDecode(e.guardado) as Map<String, dynamic>;
    expect(o['colocacion'], 'cuadro');
    expect(o['esquina'], 'arriba-izquierda');
    expect(o['tamano'], 'grande');
    expect(Escenario.leer(e.guardado).guardado, e.guardado);
    expect(e.rasgo('peinado'), 4);
    expect(e.rasgo('pelo'), kElenco['ines']!['pelo']);
  });

  test('lo que no se reconoce vuelve al de partida', () {
    for (final String? roto in <String?>[
      null,
      '',
      'no es json',
      '[]',
      '{"quien":"nadie","sala":3,"colocacion":"techo","esquina":"centro",'
          '"asiento":null,'
          '"retoque":{"peinado":99,"piel":"#000000","altura":2}}',
    ]) {
      expect(
        Escenario.leer(roto).guardado,
        const Escenario().guardado,
        reason: '$roto',
      );
    }
  });

  test('otro personaje llega como es, sin lo cambiado al anterior', () {
    final Escenario e = const Escenario(
      retoque: <String, Object>{'gafas': 0},
    ).con(quien: 'bruno');
    expect(e.retoque, isEmpty);
    expect(const Escenario().con(sala: 'cafe').quien, 'ines');
  });

  test('el dibujo empaquetado no puede pedir nada fuera', () {
    final String pagina = File(
      'assets/narrador/narrador.html',
    ).readAsStringSync();
    expect(pagina, contains("default-src 'none'"));
    expect(pagina, isNot(contains('/*NARRADOR*/')));
    expect(RegExp('https?://').hasMatch(pagina), isFalse);
  });

  testWidgets('la hoja enciende al narrador y guarda lo que se elige', (
    WidgetTester tester,
  ) async {
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: const Scaffold(
            body: SingleChildScrollView(child: AjustesDelNarrador()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Quién lee'), findsNothing);
    await tester.tap(find.text('Narrador en pantalla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teo'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Azotea de noche'));
    await tester.tap(find.text('Azotea de noche'));
    await tester.pumpAndSettle();
    final Escenario e = Escenario.leer(await db.ajuste(kEscenario));
    expect((e.visible, e.quien, e.sala), (true, 'teo', 'azotea'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
