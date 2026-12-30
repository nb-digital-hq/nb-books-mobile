// El narrador de NB Books dentro del teléfono: dibuja lo que la app le dice con
// `narrador.poner(...)`. El dibujo, los gestos y el globo son los del PC; aquí solo se
// lleva el compás. Se empaqueta con `tool/exportar_narrador.mjs`.
import { leerEscenario, lookDe } from '@narrador/aspecto';
import { encuadrar, Escena, sobreLaCabeza } from '@narrador/escena';
import { enElGlobo } from '@narrador/globo';
import { duracionDe, gestoDe, QUIETO_A } from '@narrador/vida';

interface Estado {
  escenario: string;
  frase: string;
  sonando: boolean;
  velocidad: number;
  /** Por dónde va la frase, de 0 a 1, si la voz lo sabe. */
  avance: number | null;
  libro: [string, string];
  quieto: boolean;
  /** Fondo, texto y borde del globo: los del tema de la app. */
  colores: [string, string, string];
}

const POR_SEGUNDO = 12;
/** Hasta este ancho no cabe un globo sobre la cabeza: lo que dice va en una franja debajo. */
const PEQUENO = 300;
/** Lo que mide esa franja; `medidaDelCuadro` cuenta con ella. */
const FRANJA = 52;
const LETRAS = 100;
const estado: Estado = {
  escenario: '',
  frase: '',
  sonando: false,
  velocidad: 1,
  avance: null,
  libro: ['#8c3038', '#e0bd72'],
  quieto: false,
  colores: ['#fff', '#111', '#888']
};

const pieza = <T extends HTMLElement>(id: string) => document.getElementById(id) as T;
const [lienzo, voz, dichas, faltan] = [
  pieza<HTMLCanvasElement>('lienzo'),
  pieza('voz'),
  pieza('dichas'),
  pieza('faltan')
];
const ahora = () => performance.now() / 1000;
const nacio = ahora();
let [empezo, callo, cuenta, dicho, pedido, ultimo] = [nacio, nacio, 0, 0, 0, -1];
let escena: Escena | null = null;
let lupa: ReturnType<typeof encuadrar>['lupa'] | null = null;
/** Cuántas letras caben de una vez: en la franja se mide, que la letra del sistema cambia. */
let caben = LETRAS;

function montar() {
  const [w, h] = [innerWidth, innerHeight];
  if (w < 8 || h < 8) return;
  const e = leerEscenario(estado.escenario);
  const pequeno = w <= PEQUENO;
  document.body.classList.toggle('pequeno', pequeno);
  caben = LETRAS;
  const alto = pequeno && e.globo ? h - FRANJA : h;
  const encuadre = encuadrar(w * devicePixelRatio, alto * devicePixelRatio);
  lupa = encuadre.lupa;
  escena = new Escena(
    { look: lookDe(e), sala: e.sala, asiento: e.asiento, libro: estado.libro },
    encuadre.planta
  );
  lienzo.width = escena.planta.w * lupa.veces;
  lienzo.height = escena.planta.h * lupa.veces;
  // A su medida justa: cada punto, un número entero de píxeles de pantalla.
  lienzo.style.width = `${(escena.planta.w * encuadre.lado) / devicePixelRatio}px`;
  lienzo.style.height = `${(escena.planta.h * encuadre.lado) / devicePixelRatio}px`;
  voz.style.bottom = pequeno ? '0' : `${sobreLaCabeza(escena.planta) * 100}%`;
}

/** Devuelve si queda algo por mover. */
function pintar(): boolean {
  if (!escena || !lupa) return false;
  const { frase, sonando, velocidad, avance, quieto } = estado;
  const t = ahora();
  const dura = duracionDe(frase, velocidad);
  const va = avance ?? (t - empezo) / dura;
  if (sonando) dicho = Math.min(1, Math.max(0, va));
  const callado = sonando ? 0 : t - callo;
  const gesto = gestoDe(
    { t: t - nacio, frase, enFrase: va * dura, dura, sonando, callado, cuenta },
    quieto
  );
  const cuadro = escena.pintar(gesto, quieto ? 0 : t - nacio, sonando);
  if (lupa.ampliar(cuadro)) lienzo.getContext('2d')?.putImageData(lupa.datos, 0, 0);
  escribir();
  return sonando || (!quieto && callado < QUIETO_A);
}

function escribir() {
  const franja = document.body.classList.contains('pequeno');
  for (;;) {
    const g = enElGlobo(estado.frase, dicho, caben);
    // La franja es parte del cuadro y se queda aunque no haya nada que decir.
    voz.hidden = !leerEscenario(estado.escenario).globo || (!g.texto && !franja);
    dichas.textContent = g.texto.slice(0, g.vistas);
    faltan.textContent = g.texto.slice(g.vistas);
    if (!franja || voz.hidden || caben <= 12 || voz.scrollHeight <= voz.clientHeight) return;
    caben = Math.max(12, Math.floor(caben * 0.88));
  }
}

function vuelta(ms: number) {
  pedido = 0;
  const n = Math.floor((ms / 1000) * POR_SEGUNDO);
  if (n !== ultimo) {
    ultimo = n;
    // Oculto no se pinta, y dormido ya no cambia nada.
    if (!document.hidden && !pintar()) return;
  }
  seguir();
}
const seguir = () => {
  pedido ||= requestAnimationFrame(vuelta);
};

function poner(nuevo: Partial<Estado>) {
  const antes = { ...estado };
  Object.assign(estado, nuevo);
  if (estado.frase !== antes.frase) {
    [empezo, dicho] = [ahora(), 0];
    cuenta += 1;
  }
  if (estado.sonando !== antes.sonando) {
    // Al seguir tras una pausa, la frase continúa por donde iba.
    if (estado.sonando) empezo = ahora() - dicho * duracionDe(estado.frase, estado.velocidad);
    else callo = ahora();
  }
  const [fondo, texto, borde] = estado.colores;
  const raiz = document.documentElement.style;
  raiz.setProperty('--fondo', fondo);
  raiz.setProperty('--texto', texto);
  raiz.setProperty('--borde', borde);
  if (nuevo.escenario !== undefined || nuevo.libro) montar();
  seguir();
}

addEventListener('resize', () => {
  montar();
  seguir();
});
document.addEventListener('visibilitychange', seguir);
Object.assign(globalThis, { narrador: { poner } });
