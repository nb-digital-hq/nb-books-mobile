# Lector

> **Estado:** Implementado.

## Superficie

El lector pinta el marcado que devuelve el motor en una vista web local (`webview_flutter`). La página es HTML
generada por la app (`lector_html.dart`): su política de contenido solo admite datos incrustados, la navegación
fuera de la página se bloquea y el marcado ya llega saneado por el motor. Las imágenes del libro se incrustan como
datos.

* **Paginado:** columnas CSS del ancho exacto de la vista, así que pasar página desplaza un ancho y nunca arrastra
  media línea. Tocar los bordes o deslizar pasa página; el centro muestra los controles.
* **Continuo:** el capítulo se desplaza seguido.
* **Pie y barra de posición:** el pie enseña el título del capítulo (del índice del libro) y la página dentro del
  capítulo que informa la página web. El porcentaje es el del texto (`totalProgression` del Locator), el mismo que
  enseña la biblioteca. Al abrir, el motor da dónde empieza cada capítulo en esa escala, y la barra salta al capítulo
  que contiene el punto elegido y, dentro, a la parte proporcional.
* **Colores:** fondo, letra y tema se aplican a la página en cuanto cambian, con la hoja de ajustes abierta. Los
  colores que trae el propio libro no mandan sobre los de la lectura: un texto negro del libro sobre el fondo de
  noche no se leería.
* **Composición:** la vista web va a pantalla completa con una franja reservada abajo, y el pie se superpone en esa
  franja. Dentro de un `Column`, la vista web con composición híbrida quedaba tapada en las compilaciones de
  publicación aunque su contenido estuviera pintado.
* **Proceso de pintado (Android):** el WebView pinta en un proceso aparte que Android rebaja a "en caché"
  mientras la vista no se ve, y algunos fabricantes congelan esos procesos sin despertarlos después.
  `PrincipalActivity` fija la prioridad del proceso en cuanto la vista existe (`setRendererPriorityPolicy`) y avisa por
  `com.nbbooks/lector`. La carga puede empezar con ese aviso o tras montar la vista. Si en diez segundos la página no responde, se rehace la
  vista una vez y, si tampoco, se dice qué hacer en lugar de dejar una hoja en blanco.
* **Ajustes del libro:** tamaño de letra, interlineado, márgenes, letra con remates, justificado y paginado.
* PDF y cómic se pintan como imágenes de página que produce el motor.

## Posición

Al cambiar de página, la vista web informa del primer bloque visible (sin contar los que envuelven a otros, como
un diario entero dentro de una cita, que estarían siempre a la vista) y el motor devuelve su Locator, que se guarda
como posición del dispositivo `telefono`. Al abrir, la app sitúa el libro en esa posición; si la vista aún no tiene
tamaño, el destino espera a tenerlo. Si el PC va más adelante, al abrir
un aviso lo dice con su porcentaje y ofrece **Ir ahí**; el menú conserva "Ir a donde voy en el PC" para más tarde.

## Selección y anotaciones

Pulsar y mantener elige la palabra; arrastrar sin soltar extiende la selección, aunque cruce párrafos. Si la pulsación
larga del sistema se adelanta y se queda el toque, la selección que deja (y la que se ajusta con sus tiradores) se
sigue igual, y la barra para anotar aparece. La selección es propia de la página
y no usa el menú contextual del sistema, que en la vista web incrustada la cancelaba. Con texto elegido aparece la
barra con Nota, Resaltar, Subrayar y Copiar. Cada anotación guarda el Locator de la cita (`locator_for_quote`), y
tocar una marca la abre. Al pintarla, la cita se busca en el capítulo sin contar espacios (entre dos párrafos el
Locator lleva un espacio que el documento no tiene) y, si la frase se repite, gana la aparición precedida del
contexto `before` del Locator. Las anotaciones son inmutables: editar una nota es darla de baja y crear otra.

## Voz y avance automático

"Leer en voz alta" usa las voces del sistema (`flutter_tts`) con el texto que da el motor desde la posición actual, frase a
frase (`application/frases_de_voz.dart`, con los límites de NB Books). La página la ilumina con la API de resaltado de
CSS, que no toca el documento (`nb.decir`), y pasa la hoja y el capítulo. Solo si lo que sonaba estaba a la vista: a quien
se va a otra página no se le trae de vuelta. El manifiesto declara `TTS_SERVICE`; sin eso, desde Android 11 la app no ve
el motor de voz.

El avance automático desplaza el texto a una velocidad fija mientras el lector está abierto.

## Sesiones

Abrir el lector empieza una sesión con el Locator inicial; cerrarlo la termina con el final y lanza una
sincronización. Las referencias a la base de datos y a la sincronización se toman al montar la pantalla, porque al
desmontarla ya no se puede leer de los proveedores.

El motor devuelve el lomo del EPUB con su apertura. La incrustación de imágenes del capítulo se
ejecuta en otro isolate y el lector prepara la página siguiente de PDF y cómic. El cierre del lector
vacía la última posición en espera. La voz divide el texto en fragmentos adecuados al sintetizador
y continúa por los capítulos o por las páginas con texto.

## El narrador en pantalla

Un adorno de la voz (`lib/features/narrador/`), nunca un control: el lector de pantalla no lo ve y lo que dice su globo
ya está en el libro.

| Pieza | Qué hace |
|---|---|
| `assets/narrador/narrador.html` | El dibujo, los gestos y el globo de NB Books, empaquetados con `tool/exportar_narrador.mjs`. No se edita a mano |
| `elenco.dart` | Generado por el mismo script: lo que se puede elegir |
| `escenario.dart` | Lo elegido, en el ajuste `narrador_en_pantalla`, con la misma forma que `narrator_stage` en el PC |
| `narrador_en_pantalla.dart` | La vista web y lo que se le manda: solo lo que cambia |
| `narrador_en_esquina.dart` | El cuadro en una de las cuatro esquinas: tres tamaños, y se arrastra |
| `voz_del_telefono.dart`, `ajustes_de_voz.dart` | Las voces del sistema, la elegida para cada idioma y el ritmo (ajuste `voz_del_telefono`). Cada una se oye antes de elegirla |

Se dibuja en una vista web y no en Dart para que sea el mismo personaje sin mantener dos dibujos. La página no tiene
red (`default-src 'none'`) ni navegación, y no recibe toques: los de encima son de la app. Pinta a 12 fotogramas por
segundo y, 46 segundos después de callarse, deja de hacerlo.

El ritmo sale de las frases medidas del audiolibro o, en voz alta, de la palabra que anuncia la voz del teléfono; si no
la anuncia, de lo que se calcula que dura la frase. En el lector, la página se encoge para dejarle sitio y conserva la
posición, como al girar el teléfono.

En una esquina no se encoge: `nb.hueco` aparta el texto con el mismo código que NB Books (`hueco_js.dart`, que genera
`tool/exportar_narrador.mjs`). En un PDF o un cómic no hay texto que apartar y se reparte la pantalla con el libro.

El sintetizador es uno para toda la app (`ttsProvider`): sus avisos llegan por un canal único y una segunda instancia
se los quitaría a la que está leyendo.
