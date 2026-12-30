// Dibuja la madera y los adornos del librero con el código de NB Books y los deja en
// assets/librero/. El teléfono no dibuja SVG ni calcula vetas: usa estas imágenes.
// Si cambian allí, se vuelven a exportar; a mano no se editan.
//
// Uso: node tool/exportar_librero.mjs <ruta al repositorio de NB Books>
// Necesita `rsvg-convert` y `magick`.
import { execFileSync } from 'node:child_process';
import { mkdirSync, rmSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const origen = process.argv[2];
if (!origen) throw new Error('Falta la ruta al repositorio de NB Books.');
const librero = path.resolve(origen, 'src/lib/ui/librero');
const destino = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../assets/librero');
rmSync(destino, { recursive: true, force: true });
mkdirSync(destino, { recursive: true });

const guardar = (entrada, datos, nombre, calidad) =>
  execFileSync('magick', [...entrada, '-quality', String(calidad), '-define', 'webp:method=6', path.join(destino, `${nombre}.webp`)], {
    input: datos
  });

// `madera.ts` pinta en un lienzo: aquí basta con quedarse con sus píxeles.
let pintado;
globalThis.document = {
  createElement: () => ({
    width: 0,
    height: 0,
    getContext: () => ({
      createImageData: (width, height) => ({ width, height, data: new Uint8ClampedArray(width * height * 4) }),
      putImageData: (imagen) => (pintado = imagen)
    }),
    toDataURL: () => {
      hechas.push(pintado);
      return '';
    }
  })
};
const hechas = [];

const { MADERAS } = await import(pathToFileURL(path.join(librero, 'aspecto.ts')));
const { tablonesDe } = await import(pathToFileURL(path.join(librero, 'madera.ts')));
for (const madera of MADERAS) {
  hechas.length = 0;
  tablonesDe(madera);
  for (const [k, parte] of ['canto', 'fondo'].entries()) {
    const { width, height, data } = hechas[k];
    guardar(['-size', `${width}x${height}`, '-depth', '8', 'rgba:-', '-alpha', 'off'], Buffer.from(data.buffer), `${madera}-${parte}`, 80);
  }
}

// Al triple, que es la densidad de un teléfono.
const { ADORNOS, imagenDeAdorno } = await import(pathToFileURL(path.join(librero, 'adornos.ts')));
for (const nombre of Object.keys(ADORNOS)) {
  const svg = decodeURIComponent(imagenDeAdorno(nombre).slice('data:image/svg+xml,'.length));
  guardar(['png:-'], execFileSync('rsvg-convert', ['--zoom', '3'], { input: svg }), nombre, 88);
}
console.log(`Librero exportado desde ${librero}.`);
