/// Partir un texto en las frases que dice la voz, con los mismos límites que NB Books
/// en el PC (`src-tauri/src/voice/frases.rs`): una a una se pueden iluminar en la
/// página, escribir en el globo del narrador y pasar la hoja a tiempo.
library;

/// Por debajo, una frase se junta con la siguiente de su párrafo: un «Sí.» suelto suena
/// entrecortado.
const int _minimo = 40;

/// Por encima, se parte por dentro.
const int _maximo = 300;

/// Abreviaturas que acaban en punto y no cierran la frase.
const Set<String> _abreviaturas = <String>{
  'sr', 'sra', 'srta', 'sres', 'dr', 'dra', 'd', 'dña', 'ud', 'uds', 'vd', //
  'vds', 'st', 'sto', 'sta', 'mr', 'mrs', 'ms', 'messrs', 'jr', 'prof', //
  'gral', 'gen', 'col', 'cap', 'capt', 'lt', 'rev', 'hon', 'esq', 'p', 'pp', //
  'pág', 'págs', 'vol', 'núm', 'fig', 'vs', 'exmo',
};

final RegExp _final = RegExp(
  r'''[.!?…]+[»”"')\]]*\s+(?=[—–-]?\s?[¿¡«“"'(\[]*[\p{Lu}\d])''',
  unicode: true,
);
final RegExp _palabraFinal = RegExp(r'([\p{L}]+)\.\s+$', unicode: true);
final RegExp _abre = RegExp(r'^[—–\-¿¡«“"(\[]|^[\p{Lu}\d]', unicode: true);
final RegExp _espacios = RegExp(r'\s+');
final RegExp _pausa = RegExp(r'[;:—,]\s');

/// Las frases de [texto], en orden y sin perder nada de lo que se dice.
Iterable<String> frasesDeVoz(String texto) sync* {
  for (final String parrafo in _parrafos(texto)) {
    String junta = '';
    for (final String frase in _oraciones(parrafo)) {
      junta = junta.isEmpty ? frase : '$junta $frase';
      if (junta.length >= _minimo) {
        yield* _cortas(junta);
        junta = '';
      }
    }
    if (junta.isNotEmpty) yield* _cortas(junta);
  }
}

/// Un salto de línea separa párrafos o títulos salvo que parta una frase, como en las
/// líneas de un PDF.
Iterable<String> _parrafos(String texto) sync* {
  String actual = '';
  for (final String cruda in texto.split('\n')) {
    final String linea = cruda.replaceAll(_espacios, ' ').trim();
    if (linea.isEmpty) continue;
    if (actual.isNotEmpty && _abre.hasMatch(linea)) {
      yield actual;
      actual = linea;
    } else {
      actual = actual.isEmpty ? linea : '$actual $linea';
    }
  }
  if (actual.isNotEmpty) yield actual;
}

Iterable<String> _oraciones(String parrafo) sync* {
  int desde = 0;
  for (final Match m in _final.allMatches(parrafo)) {
    final String hasta = parrafo.substring(desde, m.end);
    final String? palabra = _palabraFinal.firstMatch(hasta)?.group(1);
    // «Sr. Ruiz» y «J. R. R. Tolkien» no acaban ahí.
    if (palabra != null &&
        (palabra.length == 1 ||
            _abreviaturas.contains(palabra.toLowerCase()))) {
      continue;
    }
    yield hasta.trim();
    desde = m.end;
  }
  if (desde < parrafo.length) yield parrafo.substring(desde).trim();
}

/// Una frase larguísima, por sus pausas y, si no tiene, entre dos palabras.
Iterable<String> _cortas(String frase) sync* {
  String resto = frase;
  while (resto.length > _maximo) {
    final String ventana = resto.substring(0, _maximo);
    int? tras(RegExp r) => r
        .allMatches(ventana)
        .map((Match m) => m.end)
        .where((int e) => e > _maximo ~/ 3)
        .lastOrNull;
    int corte = tras(_pausa) ?? tras(_espacios) ?? _maximo;
    // Nunca entre las dos mitades de un carácter.
    if ((resto.codeUnitAt(corte - 1) & 0xFC00) == 0xD800) corte--;
    yield resto.substring(0, corte).trimRight();
    resto = resto.substring(corte).trimLeft();
  }
  if (resto.isNotEmpty) yield resto;
}
