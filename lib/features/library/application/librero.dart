import 'dart:math' as math;

/// El librero: qué grosor, qué alto y qué encuadernación tiene cada lomo, y en qué
/// balda cae. Las mismas cuentas que `ui/librero/` en NB Books, a la medida de un
/// teléfono: un libro se reconoce por su lomo en los dos.

/// Un número que siempre es el mismo para el mismo texto.
int huellaDe(String texto) {
  int h = 0x811c9dc5;
  for (final int u in texto.codeUnits) {
    h = ((h ^ u) * 0x01000193) & 0xffffffff;
  }
  h = ((h ^ (h >> 15)) * 0x85ebca77) & 0xffffffff;
  return h ^ (h >> 13);
}

enum Madera { nogal, roble, cerezo, pino, ebano, blanca }

enum Decoracion { mixta, plantas, clasica, acogedora, ninguna }

/// Cómo se quiere el librero. Se guarda como `madera:decoracion`.
class AspectoDelLibrero {
  const AspectoDelLibrero([
    this.madera = Madera.nogal,
    this.decoracion = Decoracion.mixta,
  ]);

  /// Lo que no se reconozca vuelve al de partida.
  factory AspectoDelLibrero.leer(String? guardado) {
    final List<String> p = (guardado ?? '').split(':');
    return AspectoDelLibrero(
      Madera.values.asNameMap()[p.first] ?? Madera.nogal,
      Decoracion.values.asNameMap()[p.last] ?? Decoracion.mixta,
    );
  }

  final Madera madera;
  final Decoracion decoracion;

  String get guardado => '${madera.name}:${decoracion.name}';
}

/// Los adornos, con lo que miden. Sus dibujos están en `assets/librero/`.
enum Adorno {
  potos(108, 132),
  helecho(118, 122),
  cactus(66, 104),
  suculenta(74, 60),
  lengua(78, 148),
  globo(104, 142),
  reloj(92, 104),
  lampara(118, 138),
  vela(58, 128),
  arena(62, 104),
  gato(132, 66),
  taza(70, 76),
  farol(70, 124),
  cuadro(104, 122),
  buho(74, 94);

  const Adorno(this._ancho, this._alto);
  final int _ancho;
  final int _alto;

  static const double _escala = 0.8;
  double get ancho => _ancho * _escala;
  double get alto => _alto * _escala;

  /// Con el aire que deja a cada lado.
  double get sitio => ancho + 20;
}

const Map<Decoracion, List<Adorno>> _deCada = <Decoracion, List<Adorno>>{
  Decoracion.plantas: <Adorno>[
    Adorno.potos,
    Adorno.cactus,
    Adorno.helecho,
    Adorno.suculenta,
    Adorno.lengua,
  ],
  Decoracion.clasica: <Adorno>[
    Adorno.globo,
    Adorno.reloj,
    Adorno.lampara,
    Adorno.vela,
    Adorno.arena,
  ],
  Decoracion.acogedora: <Adorno>[
    Adorno.gato,
    Adorno.taza,
    Adorno.farol,
    Adorno.cuadro,
    Adorno.buho,
  ],
  Decoracion.mixta: <Adorno>[
    Adorno.potos,
    Adorno.globo,
    Adorno.gato,
    Adorno.reloj,
    Adorno.suculenta,
    Adorno.lampara,
    Adorno.buho,
    Adorno.helecho,
    Adorno.cuadro,
  ],
  Decoracion.ninguna: <Adorno>[],
};

/// El alto del hueco de una balda.
const double kHueco = 196;

enum Encuadernacion { lisa, nervios, etiqueta, filetes, bolsillo }

class Lomo {
  const Lomo(this.ancho, this.alto, this.encuadernacion);
  final double ancho;
  final double alto;
  final Encuadernacion encuadernacion;
}

/// El grosor de un lomo. Crece con la raíz de lo largo: en proporción directa, un tomo
/// de mil páginas ocuparía media balda. Sin saberlo, uno medio.
///
/// El más fino es algo más ancho que en el PC, para acertar con el dedo.
double grosorDe(int? largo) => largo == null || largo <= 0
    ? 40
    : (14 + 1.75 * math.sqrt(largo)).clamp(32, 80).roundToDouble();

/// Los tomos de una serie salen iguales, como en una estantería de verdad.
Lomo lomoDe({required String id, String? serie, int? largo}) {
  final int h = huellaDe(
    serie != null && serie.isNotEmpty ? 'serie:$serie' : id,
  );
  return Lomo(
    grosorDe(largo),
    142.0 + (h % 9) * 5,
    Encuadernacion.values[(h >> 8) % Encuadernacion.values.length],
  );
}

/// Lo que hay en una balda: los libros `[desde, hasta)` y sus adornos.
class Balda {
  const Balda({
    required this.desde,
    required this.hasta,
    this.antes,
    this.despues = const <Adorno>[],
    this.recostado = false,
  });
  final int desde;
  final int hasta;
  final Adorno? antes;
  final List<Adorno> despues;

  /// El último libro se apoya en el de al lado.
  final bool recostado;
}

/// Lo que pide de más un libro recostado.
const double kRecuesto = 24;

/// Por debajo de esto, un adorno le quitaría a la balda demasiados libros.
const double _baldaConAdorno = 280;

/// Reparte los libros en baldas por su orden. El adorno cambia de lado y hay baldas
/// que van solo de libros. `minimas` completa el mueble hasta llenar la pantalla.
List<Balda> repartir(
  List<Lomo> lomos,
  double ancho,
  Decoracion decoracion, {
  int minimas = 0,
}) {
  final List<Adorno> cuales = _deCada[decoracion]!;
  final bool adornan = cuales.isNotEmpty && ancho >= _baldaConAdorno;
  int turno = 0;
  Adorno otro() => cuales[turno++ % cuales.length];

  // Los que quepan holgados, dos como mucho.
  List<Adorno> vestir(double sitio) {
    final List<Adorno> puestos = <Adorno>[];
    while (puestos.length < 2 && sitio > 160) {
      final Adorno a = otro();
      puestos.add(a);
      sitio -= a.sitio;
    }
    return puestos;
  }

  final List<Balda> baldas = <Balda>[];
  int i = 0;
  while (i < lomos.length) {
    final int n = baldas.length;
    final Adorno? adorno = adornan && n % 3 != 1 ? otro() : null;
    double queda = ancho - (adorno?.sitio ?? 0);
    final int desde = i;
    while (i < lomos.length && (i == desde || lomos[i].ancho <= queda)) {
      queda -= lomos[i].ancho;
      i++;
    }
    final bool recostado =
        i - desde > 2 && lomos[i - 1].ancho < 52 && queda >= kRecuesto;
    if (recostado) {
      queda -= kRecuesto;
    }
    final bool alFinal = n % 3 == 0;
    baldas.add(
      Balda(
        desde: desde,
        hasta: i,
        antes: alFinal ? null : adorno,
        despues: <Adorno>[
          if (alFinal) ?adorno,
          // La última se queda a medias: lo que sobra se viste.
          if (adornan && i >= lomos.length) ...vestir(queda),
        ],
        recostado: recostado,
      ),
    );
  }
  while (baldas.length < minimas) {
    baldas.add(
      Balda(
        desde: i,
        hasta: i,
        despues: adornan ? vestir(math.min(ancho, 420)) : const <Adorno>[],
      ),
    );
  }
  return baldas;
}
