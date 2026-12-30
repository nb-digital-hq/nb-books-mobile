import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/suite/suite_hub.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'reconoce la invitación única de NB Mesh y no la confunde con NB Books',
    () {
      expect(esInvitacionNbMesh('nbmesh:v1:eyJ2IjoxfQ'), isTrue);
      expect(esInvitacionNbMesh('  NBMESH:V1:abc  '), isTrue);
      expect(esInvitacionNbMesh('nbmesh:v1:'), isFalse);
      expect(esInvitacionNbMesh('{"host":"10.0.0.2","puerto":8831}'), isFalse);
      expect(esInvitacionNbMesh('nbmesh:v1:${'a' * 5000}'), isFalse);
    },
  );

  test('sin canal nativo, NB Hub Mobile cuenta como no instalado', () async {
    const MethodChannel canal = MethodChannel('prueba/sin-canal');
    const NbHubMobile hub = NbHubMobile(canal);
    expect(await hub.instalado(), isFalse);
    expect(await hub.abrir(), isFalse);
  });

  test('pregunta al sistema por el paquete de NB Hub Mobile', () async {
    const MethodChannel canal = MethodChannel('prueba/sistema');
    final List<String> llamadas = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (MethodCall c) async {
          llamadas.add(c.method);
          return true;
        });
    const NbHubMobile hub = NbHubMobile(canal);
    expect(await hub.instalado(), isTrue);
    expect(await hub.abrir(), isTrue);
    expect(llamadas, <String>['hubInstalado', 'abrirHub']);
  });
}
