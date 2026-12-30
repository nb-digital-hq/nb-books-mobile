import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/core/i18n/i18n.dart';
import 'package:nb_books_mobile/features/profile/perfil.dart';
import 'package:nb_books_mobile/features/suite/lectura_del_dia.dart';

Estadisticas _est({required List<int> semana, required int racha}) =>
    Estadisticas(
      libros: 1,
      descargados: 1,
      leyendo: 1,
      terminados: 0,
      anotaciones: 0,
      minutos: 0,
      minutosSemana: 0,
      racha: racha,
      diasSemana: semana,
    );

void main() {
  test('los tamaños llevan coma o punto según el idioma', () {
    addTearDown(() => fijarIdioma(Idioma.es));
    expect(bytesLegibles(1992294), '1,9 MB');
    fijarIdioma(Idioma.en);
    expect(bytesLegibles(1992294), '1.9 MB');
    expect(bytesLegibles(20971520), '20 MB');
  });

  test('la lectura del día sigue el formato lectura-v1 del PC', () {
    final Map<String, Object> j = lecturaDelDia(
      _est(semana: <int>[0, 0, 5, 0, 12, 30, 25], racha: 3),
      DateTime.utc(2026, 12, 24, 15),
    );
    expect(j, <String, Object>{
      'version': 1,
      'app': 'nb.books',
      'actualizado': 1798124400,
      'minutosHoy': 25,
      'paginasHoy': 0,
      'rachaDias': 3,
      'metaMinutos': 0,
    });
  });

  test('se publica en puentes/ sin dejar el temporal', () async {
    final Directory base = await Directory.systemTemp.createTemp('lectura');
    addTearDown(() => base.delete(recursive: true));
    await publicarLectura(
      _est(semana: <int>[0, 0, 0, 0, 0, 0, 14], racha: 1),
      base: base,
    );
    final List<String> nombres = Directory(
      '${base.path}/puentes',
    ).listSync().map((FileSystemEntity f) => f.uri.pathSegments.last).toList();
    expect(nombres, <String>[archivoLectura]);
    final Object? j = jsonDecode(
      File('${base.path}/puentes/$archivoLectura').readAsStringSync(),
    );
    expect((j! as Map<String, Object?>)['minutosHoy'], 14);
  });
}
