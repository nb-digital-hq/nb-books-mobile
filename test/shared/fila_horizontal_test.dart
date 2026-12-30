import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_books_mobile/shared/widgets/fila_horizontal.dart';

void main() {
  testWidgets('con la letra del teléfono al doble no corta el texto', (
    WidgetTester t,
  ) async {
    Future<double> alto(double escala) async {
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(escala)),
            child: ListView(
              children: const <Widget>[
                FilaHorizontal(children: <Widget>[Text('Todos'), Text('Más')]),
              ],
            ),
          ),
        ),
      );
      return t.getSize(find.byType(FilaHorizontal)).height;
    }

    final double normal = await alto(1);
    expect(await alto(2), closeTo(normal * 2, 1));
    expect(t.getSize(find.byType(FilaHorizontal)).width, 800);
  });
}
