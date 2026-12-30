import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/features/settings/icono_app_screen.dart';
import 'package:nb_books_mobile/features/settings/iconos_app.dart';
import 'package:nb_books_mobile/features/settings/privacidad_screen.dart';
import 'package:nb_books_mobile/shared/theme/nb_theme.dart';

void main() {
  test('la lista, los colores y el manifiesto dicen los mismos íconos', () {
    final Map<String, dynamic> json =
        jsonDecode(File('tool/colores_de_iconos.json').readAsStringSync())
            as Map<String, dynamic>;
    final String xml = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(
      kIconosApp.map(((String, String, Color) i) => i.$1).toSet(),
      <String>{...json.keys},
    );
    for (final (String clave, String _, Color color) in kIconosApp) {
      expect(
        '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
        (json[clave] as String).toUpperCase(),
      );
      expect(xml, contains('android:name=".Icono_$clave"'));
      expect(
        File(
          'android/app/src/main/res/mipmap-anydpi-v26/icono_$clave.xml',
        ).existsSync(),
        isTrue,
      );
    }
    // Al actualizar desde la 1.0 no se pierde el acceso de la pantalla de inicio.
    expect(xml, contains('android:name=".MainActivity"'));
    expect('android:enabled="true"'.allMatches(xml), hasLength(1));
  });

  // Con el disco puesto, cada color enseña el ícono de fábrica dentro de otro.
  testWidgets('la figura del ícono no lleva fondo propio', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      final ui.Image f = await decodeImageFromList(
        File(
          'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_foreground.png',
        ).readAsBytesSync(),
      );
      final ByteData d = (await f.toByteData())!;
      int alfa(int x, int y) => d.getUint8((y * f.width + x) * 4 + 3);
      // Dentro de donde iba el disco, por encima de la figura; y la figura.
      expect(alfa(f.width ~/ 2, f.height ~/ 4), 0);
      expect(alfa(f.width ~/ 2, f.height ~/ 2), 255);
    });
  });

  Future<void> poner(WidgetTester tester, Widget pantalla) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: NbTheme.build(kNbThemes.first.key),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.6),
            ),
            child: pantalla,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('elegir uno lo pide a Android y lo marca', (
    WidgetTester tester,
  ) async {
    const MethodChannel canal = MethodChannel('com.nbbooks/inicio');
    final List<Object?> pedidos = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (
      MethodCall m,
    ) async {
      if (m.method == 'ponerIcono') pedidos.add(m.arguments);
      return m.method == 'icono' ? '' : null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        canal,
        null,
      ),
    );
    await poner(tester, const IconoAppScreen());
    final (String clave, String nombre, _) = kIconosApp.first;
    await tester.tap(find.bySemanticsLabel(nombre));
    await tester.pump();
    expect(pedidos, <Object?>[clave]);
    expect(
      tester.getSemantics(find.bySemanticsLabel(nombre)),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Privacidad cabe con letra grande en un teléfono pequeño', (
    WidgetTester tester,
  ) async {
    await poner(tester, const PrivacidadScreen());
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
