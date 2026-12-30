// El hueco que el texto deja en una esquina, tal como lo hace NB Books, a disposición de
// la página del lector, y con él a qué párrafo se vuelve.
import { parrafoDe, seLee } from '@lector/anclaje';
import { HuecoEnElTexto } from '@lector/hueco';

Object.assign(globalThis, { HuecoEnElTexto, parrafoDe, seLee });
