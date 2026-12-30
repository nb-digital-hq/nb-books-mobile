import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/suite/musica_de_lectura.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel canal = MethodChannel('com.nbbooks/sistema');

  void responder(Object? Function(MethodCall) f) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (MethodCall c) async => f(c));
  }

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, null),
  );

  test('lee las listas y descarta entradas mal formadas', () {
    final List<ListaNbSound> l = ListaNbSound.desdeJson(
      '[{"id":"pc:12","nombre":"Calma","canciones":8},'
      '{"id":"local:3","nombre":"Lluvia"},'
      '{"id":"otra:1","nombre":"X","canciones":1},'
      '{"id":"pc:4","nombre":"","canciones":1}, 5]',
    );
    expect(l.map((ListaNbSound e) => e.id), <String>['pc:12', 'local:3']);
    expect(l[1].canciones, 0);
    expect(ListaNbSound.desdeJson('no es json'), isEmpty);
  });

  test('pide playlists al canal y traduce los errores del proveedor', () async {
    responder(
      (MethodCall c) => <String, Object?>{
        'json': '[{"id":"pc:1","nombre":"Leer","canciones":3}]',
      },
    );
    final ListasNbSound ok = await const NbSoundMobile(canal).listas();
    expect(ok.motivo, isNull);
    expect(ok.listas.single.nombre, 'Leer');

    responder((MethodCall c) => <String, Object?>{'error': 'SUITE_APPS_OFF'});
    expect(
      (await const NbSoundMobile(canal).listas()).motivo,
      MotivoSinMusica.appsApagadas,
    );
  });

  test('reproducir manda el id y sin plataforma no instala nada', () async {
    String? pedido;
    responder((MethodCall c) {
      pedido = (c.arguments as Map<Object?, Object?>)['id'] as String?;
      return <String, Object?>{'json': null};
    });
    expect(await const NbSoundMobile(canal).reproducir('local:7'), isTrue);
    expect(pedido, 'local:7');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, null);
    expect(await const NbSoundMobile(canal).instalado(), isFalse);
  });
}
