import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/features/reader/presentation/lector_screen.dart';

void main() {
  test('la portada dentro de un dibujo también viaja en línea', () {
    final Directory dir = Directory.systemTemp.createTempSync('nb-portada');
    final File img = File('${dir.path}/portada.jpg')
      ..writeAsBytesSync(<int>[1, 2, 3]);
    final String html = conImagenesEnLinea(
      '<svg><image href="${img.path}"></image></svg><img src="${img.path}">'
      '<a href="/no/existe.xhtml">x</a>',
    );
    expect(html, contains('<image href="data:image/jpeg;base64,AQID"'));
    expect(html, contains('<img src="data:image/jpeg;base64,AQID"'));
    expect(html, contains('href="/no/existe.xhtml"'));
    dir.deleteSync(recursive: true);
  });
}
