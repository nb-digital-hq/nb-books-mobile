import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/offline/descargas.dart';

class _DescargasControladas extends DescargasController {
  final List<String> llamadas = <String>[];
  Completer<String?>? actual;

  @override
  Future<String?> descargar(Edicion e, {bool temporal = false}) {
    expect(actual?.isCompleted ?? true, isTrue);
    llamadas.add(e.id);
    return (actual = Completer<String?>()).future;
  }

  @override
  void cancelar(String id) => actual!.complete('cancelada');
}

Edicion _libro(String id) => Edicion(
  id: id,
  titulo: id,
  autores: '[]',
  materias: '[]',
  portada: false,
  bytes: 1,
  tipo: 'epub',
  origen: 'pc',
  anadidaEn: '',
  nombres: '[]',
);

void main() {
  test('la cola pausa, retoma y cuenta los resultados en secuencia', () async {
    final _DescargasControladas descargas = _DescargasControladas();
    final ProviderContainer contenedor = ProviderContainer(
      overrides: [descargasProvider.overrideWith(() => descargas)],
    );
    addTearDown(contenedor.dispose);
    final ColaDescargas control = contenedor.read(
      colaDescargasProvider.notifier,
    );
    final Future<void> trabajo = control.iniciar(<Edicion>[
      _libro('a'),
      _libro('b'),
    ]);
    control.pausar();
    await Future<void>.delayed(Duration.zero);
    expect(descargas.llamadas, <String>['a']);
    control.reanudar();
    await Future<void>.delayed(Duration.zero);
    expect(descargas.llamadas, <String>['a', 'a']);
    descargas.actual!.complete(null);
    await Future<void>.delayed(Duration.zero);
    expect(descargas.llamadas, <String>['a', 'a', 'b']);
    descargas.actual!.complete('error_red');
    await trabajo;
    final EstadoCola resultado = contenedor.read(colaDescargasProvider);
    expect(
      (resultado.hechos, resultado.fallos, resultado.activa),
      (1, 1, false),
    );
  });

  test('cancelar detiene la cola sin iniciar el siguiente libro', () async {
    final _DescargasControladas descargas = _DescargasControladas();
    final ProviderContainer contenedor = ProviderContainer(
      overrides: [descargasProvider.overrideWith(() => descargas)],
    );
    addTearDown(contenedor.dispose);
    final ColaDescargas control = contenedor.read(
      colaDescargasProvider.notifier,
    );
    final Future<void> trabajo = control.iniciar(<Edicion>[
      _libro('a'),
      _libro('b'),
    ]);
    control.cancelar();
    await trabajo;
    expect(descargas.llamadas, <String>['a']);
    expect(contenedor.read(colaDescargasProvider).fallos, 0);
  });
}
