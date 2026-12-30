# Almacenamiento

> **Estado:** Implementado.

## Base de datos

Drift sobre SQLite, en `nb_books.sqlite` dentro de la carpeta de datos de la app. Esquema versión `2`; una
migración publicada no se edita. Al subir de la `1`, el manifiesto se vuelve a pedir entero para traer los datos nuevos.

| Tabla | Dueño | Qué guarda |
|---|---|---|
| `ediciones` | PC o teléfono (`origen`) | Ficha, huella, tipo, ruta del archivo y de la portada, y las correcciones de «Quién es quién» (`nombres`) y lo largo que es (`largo`, nulo si no se sabe) |
| `colecciones` | PC | Colecciones con sus ediciones |
| `anotaciones` | Quien la crea | Tipo, texto, Locator, alta, baja y a quién sustituye; los trazos del PC llegan con su dibujo y se guardan sin pintarse |
| `posiciones` | Cada dispositivo | Una por edición y dispositivo (`telefono` o `pc`) |
| `sesiones` | Quien la crea | Inicio, fin y Locators de una lectura |
| `vocabulario` | Quien la crea | Palabras consultadas con su Locator |
| `tarjetas` | PC las generadas; quien la escribe, las propias (`clase`) | Tarjetas de estudio, el pasaje del que salen y su estado de repaso |
| `audiolibros` | PC la lista; el teléfono, por dónde se va y qué hay descargado | Un audiolibro por fila, con sus capítulos, frases y marcas (`detalle`) si está descargado |
| `cambios_de_nombres` | Teléfono | Correcciones de nombres que el PC aún no ha recibido, en orden |
| `repasos` | Quien repasa | El registro de calificaciones del que sale el estado |
| `notas` | PC, con propuestas del teléfono | Notas enlazadas y su revisión |
| `ajustes` | Teléfono | Versión del manifiesto, última sincronización, preferencias, nombre y ruta de la foto del perfil, búsquedas recientes y la vista elegida en Biblioteca y Estudio |

Lo que el teléfono crea lleva `pendiente` hasta que el PC lo confirma. Toda columna de posición tiene un `CHECK` que
exige JSON válido con `href` de texto; la comprobación usa `IS` y no `=`, porque un `CHECK` que da NULL deja pasar
la fila.

## Archivos

| Carpeta | Qué contiene |
|---|---|
| `libros/` | Libros descargados, nombrados por su huella |
| `libros/temporal/` | Libros traídos para leer sin descargar; se recorta sola por debajo de 300 MB, empezando por lo menos leído |
| `telefono/` | Libros añadidos desde el teléfono, copiados; el original no se toca |
| `audiolibros/` | El audio descargado, uno por archivo; `.parcial` mientras baja |
| `portadas/` | Portadas del PC |
| `perfil-<instante>` | La foto de perfil, copiada desde la galería; se borra al cambiarla o quitarla |
| caché de la app, `motor/` | Imágenes y recursos que el motor extrae al abrir |

Una descarga se escribe en `.parcial`, se reanuda con `Range` y solo se acepta si su SHA-256 coincide con la huella
del PC. El audio de un audiolibro no trae huella: se acepta si mide lo que dijo el PC, y se borra si allí se prepara de
nuevo.

## Secretos y preferencias

El `device_token`, la huella del certificado y la dirección del PC viven en el llavero del sistema
(`flutter_secure_storage`), nunca en la base. Tema, idioma y ajustes de lectura van en la tabla `ajustes`.

Biblioteca permite descargar toda la selección del PC en secuencia. La cola muestra el avance y el
resultado, y se puede pausar, reanudar o cancelar. La limpieza de la caché conserva los archivos
parciales activos. El espacio incluye las portadas del PC, que se pueden volver a descargar al
sincronizar. La pestaña principal, la vista abierta cuando se puede reanudar sin iniciar una acción de red,
la sección de Biblioteca y el desplazamiento de las listas
principales se guardan como ajustes del dispositivo.
