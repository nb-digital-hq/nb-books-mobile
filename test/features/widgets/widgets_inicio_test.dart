import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_books_mobile/core/di/providers.dart';
import 'package:nb_books_mobile/core/i18n/i18n.dart';
import 'package:nb_books_mobile/core/i18n/idioma_controller.dart';
import 'package:nb_books_mobile/data/db/database.dart';
import 'package:nb_books_mobile/features/audiobooks/escucha.dart';
import 'package:nb_books_mobile/features/sync/application/sync_controller.dart';
import 'package:nb_books_mobile/features/widgets/widgets_inicio.dart';
import 'package:nb_books_mobile/shared/theme/theme_controller.dart';

import '../../support/altavoz_falso.dart';

class _SinPc extends SyncController {
  @override
  EstadoSync build() => const EstadoSync();
  @override
  Future<void> sincronizar({bool avisar = false}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel canal = MethodChannel('com.nbbooks/inicio');
  late AppDatabase db;
  late AltavozFalso altavoz;
  late Directory dir;
  late ProviderContainer caja;
  late List<(String, Map<Object?, Object?>)> mandado;
  String? pendiente;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    altavoz = AltavozFalso();
    dir = Directory.systemTemp.createTempSync('nb-widgets');
    mandado = <(String, Map<Object?, Object?>)>[];
    pendiente = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (MethodCall m) async {
          if (m.method == 'ordenPendiente') return pendiente;
          mandado.add((m.method, m.arguments as Map<Object?, Object?>));
          return null;
        });
    caja = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        documentosProvider.overrideWithValue(dir),
        altavozProvider.overrideWithValue(altavoz),
        initialIdiomaProvider.overrideWithValue(Idioma.es),
        syncProvider.overrideWith(_SinPc.new),
      ],
    );
  });
  tearDown(() async {
    caja.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  // Como la app: escuchado, para que no se pausen sus avisos.
  Future<void> iniciar() => caja
      .listen<WidgetsDeInicio>(widgetsDeInicioProvider, (_, _) {})
      .read()
      .iniciar();

  Future<void> esperar() async {
    for (int i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Map<Object?, Object?> ultimo(String cual) =>
      mandado.lastWhere(((String, Map<Object?, Object?>) m) => m.$1 == cual).$2;

  Future<void> libro(String id, double avance, String cuando) async {
    await db
        .into(db.ediciones)
        .insert(
          EdicionesCompanion.insert(
            id: id,
            titulo: 'Libro $id',
            autores: const Value<String>('["Nathan Blackwood"]'),
            tipo: 'epub',
            anadidaEn: '2026-12-01T00:00:00Z',
          ),
        );
    await db
        .into(db.posiciones)
        .insert(
          PosicionesCompanion.insert(
            edicion: id,
            dispositivo: 'telefono',
            locator: jsonEncode(<String, dynamic>{
              'href': 'c1.xhtml',
              'type': 'application/xhtml+xml',
              'locations': <String, dynamic>{'totalProgression': avance},
            }),
            progresion: Value<double?>(avance),
            actualizadoEn: cuando,
          ),
        );
  }

  Future<void> audio(String id, int posicion, String? cuando) async {
    final File f = File('${dir.path}/$id')..writeAsStringSync('x');
    await db
        .into(db.audiolibros)
        .insert(
          AudiolibrosCompanion.insert(
            id: id,
            edicion: 'e$id',
            titulo: 'Audio $id',
            entero: true,
            duracionMs: 180000,
            bytes: 10,
            posicionMs: Value<int>(posicion),
            escuchadoEn: Value<String?>(cuando),
            detalle: Value<String?>(
              jsonEncode(<String, dynamic>{
                'capitulos': <dynamic>[
                  for (int i = 0; i < 3; i++)
                    <String, dynamic>{
                      'titulo': 'Capítulo ${i + 1}',
                      'desde_ms': i * 60000,
                      'hasta_ms': (i + 1) * 60000,
                    },
                ],
                'frases': <dynamic>[],
                'marcas': <dynamic>[],
              }),
            ),
            ruta: Value<String?>(f.path),
          ),
        );
  }

  test('sin nada invita, y nunca dice que no hay antes de mirar', () async {
    await iniciar();
    expect(
      mandado.where(((String, Map<Object?, Object?>) m) => m.$1 != 'tema'),
      isEmpty,
    );
    await esperar();
    expect(ultimo('lectura')['ruta'], '/biblioteca');
    expect(ultimo('escucha')['ruta'], '/audiolibros');
    expect(ultimo('escucha')['vacio'], isTrue);
  });

  test('enseña lo último a medias, no lo terminado', () async {
    await libro('viejo', 0.3, '2026-12-01T00:00:00Z');
    await libro('nuevo', 0.42, '2026-12-20T00:00:00Z');
    await libro('acabado', 1, '2026-12-28T00:00:00Z');
    await iniciar();
    await esperar();
    final Map<Object?, Object?> d = ultimo('lectura');
    expect(d['titulo'], 'Libro nuevo');
    expect(d['linea'], 'Nathan Blackwood');
    expect((d['dato'], d['avance'], d['ruta']), ('42 %', 42, '/leer/nuevo'));
  });

  test(
    'el porcentaje es el mismo que en Inicio: nunca más de lo leído',
    () async {
      await libro('a', 0.0467, '2026-12-01T00:00:00Z');
      await iniciar();
      await esperar();
      expect(
        (ultimo('lectura')['dato'], ultimo('lectura')['avance']),
        ('4 %', 4),
      );
    },
  );

  test('el arranque no espera a la pantalla, que el widget no abre', () {
    // Sin actividad, Android no contesta a `SystemChrome` y `main` no pasaría de ahí.
    final String fuente = File('lib/main.dart').readAsStringSync();
    expect(fuente, contains('SystemChrome.'));
    expect(fuente, isNot(contains('await SystemChrome.')));
  });

  test('con la app cerrada, reproducir sigue lo último que se oyó', () async {
    await audio('a', 30000, '2026-12-01T00:00:00Z');
    await audio('b', 70000, '2026-12-20T00:00:00Z');
    pendiente = 'alternar';
    await iniciar();
    await esperar();
    expect(caja.read(escuchaProvider)!.libro.id, 'b');
    expect((altavoz.sonando, altavoz.ms), (true, 70000));
    final Map<Object?, Object?> d = ultimo('escucha');
    expect((d['sonando'], d['linea']), (true, 'Capítulo 2'));

    // Suena y solo se repinta cuando cambia lo que se ve.
    final int antes = mandado.length;
    altavoz.avanzar(70100);
    altavoz.avanzar(70300);
    await esperar();
    expect(mandado.length, antes);

    final WidgetsDeInicio w = caja.read(widgetsDeInicioProvider);
    await w.mandar('adelante');
    expect(altavoz.ms, 100300);
    await w.mandar('atras');
    expect(altavoz.ms, 85300);
    await w.mandar('alternar');
    await esperar();
    expect(altavoz.sonando, isFalse);
    expect(ultimo('escucha')['sonando'], isFalse);
  });

  test('una orden que no existe no abre nada', () async {
    await audio('a', 0, null);
    await caja.read(widgetsDeInicioProvider).mandar('borrar');
    expect(caja.read(escuchaProvider), isNull);
  });

  test('cambian con el idioma y con el tema', () async {
    await libro('l', 0.5, '2026-12-20T00:00:00Z');
    await iniciar();
    await esperar();
    final Object? fondo = ultimo('tema')['fondo'];
    caja.read(idiomaControllerProvider.notifier).elegir(Idioma.en);
    addTearDown(() => fijarIdioma(Idioma.es));
    caja.read(themeControllerProvider.notifier).select('books_papel_claro');
    await esperar();
    expect(ultimo('lectura')['rotulo'], 'Continue reading');
    expect(ultimo('tema')['fondo'], isNot(fondo));
  });
}
