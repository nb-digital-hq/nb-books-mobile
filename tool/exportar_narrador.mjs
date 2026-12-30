// Empaqueta el narrador en pantalla de NB Books en assets/narrador/narrador.html y
// escribe en Dart lo que se puede elegir de él. Si cambia allí, se vuelve a exportar; a
// mano no se edita ninguno de los dos.
//
// Uso: node tool/exportar_narrador.mjs <ruta al repositorio de NB Books>
// Necesita las dependencias de NB Books instaladas: usa su empaquetador.
import { execFileSync } from 'node:child_process';
import { mkdirSync, readFileSync, realpathSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const origen = process.argv[2];
if (!origen) throw new Error('Falta la ruta al repositorio de NB Books.');
const pc = path.resolve(origen);
const aqui = path.dirname(fileURLToPath(import.meta.url));
const raiz = path.resolve(aqui, '..');
const narrador = path.join(pc, 'src/lib/ui/narrador');

const deVite = createRequire(realpathSync(path.join(pc, 'node_modules/vite/package.json')));
const { build } = await import(pathToFileURL(deVite.resolve('rolldown')));
const empaquetar = async (input, format, minify) => {
  const { output } = await build({
    input,
    resolve: { alias: { '@narrador': narrador, '@lector': path.join(pc, 'src/lib/ui/lector') } },
    write: false,
    logLevel: 'warn',
    output: { format, minify }
  });
  return output[0].code;
};

const codigo = await empaquetar(path.join(aqui, 'narrador/entrada.ts'), 'iife', true);
if (codigo.includes('</script')) throw new Error('El código cerraría su propia etiqueta.');
mkdirSync(path.join(raiz, 'assets/narrador'), { recursive: true });
const pagina = readFileSync(path.join(aqui, 'narrador/pagina.html'), 'utf8');
writeFileSync(
  path.join(raiz, 'assets/narrador/narrador.html'),
  pagina.replace('/*NARRADOR*/', () => codigo)
);

// El hueco del texto va dentro de la página del lector, que es una constante de Dart.
const hueco = await empaquetar(path.join(aqui, 'narrador/hueco.ts'), 'iife', true);
if (hueco.includes('</script') || hueco.includes("'''")) throw new Error('No cabe en la página.');
const huecoEnDart = path.join(raiz, 'lib/features/reader/presentation/hueco_js.dart');
writeFileSync(
  huecoEnDart,
  `// Generado por tool/exportar_narrador.mjs desde NB Books. No editar a mano.

/// Aparta el texto de una esquina: ver \`src/lib/ui/lector/hueco.ts\` en NB Books.
const String kHuecoJs = r'''
${hueco.trim()}
''';
`
);

const modulo = async (nombre) =>
  import(
    `data:text/javascript;base64,${Buffer.from(await empaquetar(path.join(narrador, nombre), 'esm', false)).toString('base64')}`
  );
const { ASIENTOS, ELENCO, SALAS } = await modulo('elenco.ts');
const { PELOS, PIELES, ROPAS } = await modulo('colores.ts');
const { CUANTAS_PRENDAS, CUANTOS_PEINADOS } = await modulo('aspecto.ts');
const { ESQUINAS, TAMANOS } = await modulo('elenco.ts');
const lista = (nombre, valores) =>
  `const List<String> ${nombre} = <String>[${valores.map((v) => `'${v}'`).join(', ')},];\n`;
const CLAVES = ['piel', 'pelo', 'arriba', 'peinado', 'prenda', 'gafas'];
const dart = path.join(raiz, 'lib/features/narrador/elenco.dart');
writeFileSync(
  dart,
  `// Generado por tool/exportar_narrador.mjs desde NB Books. No editar a mano.

${lista('kSalas', SALAS)}
${lista('kAsientos', ASIENTOS)}
${lista('kEsquinas', ESQUINAS)}
${lista('kTamanos', TAMANOS)}
${lista('kPieles', PIELES)}
${lista('kPelos', PELOS)}
${lista('kRopas', ROPAS)}
const int kPeinados = ${CUANTOS_PEINADOS};
const int kPrendas = ${CUANTAS_PRENDAS};
const int kGafas = 3;

/// Cómo es cada personaje de partida, en lo que se puede cambiar.
const Map<String, Map<String, Object>> kElenco = <String, Map<String, Object>>{
${Object.entries(ELENCO)
  .map(
    ([nombre, look]) =>
      `  '${nombre}': <String, Object>{${CLAVES.map((c) => `'${c}': ${typeof look[c] === 'number' ? look[c] : `'${look[c]}'`}`).join(', ')},},`
  )
  .join('\n')}
};
`
);
execFileSync('dart', ['format', dart, huecoEnDart]);
console.log(`Narrador exportado desde ${narrador}.`);
