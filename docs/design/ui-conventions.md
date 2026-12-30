# Convenciones de interfaz

> **Estado:** Aplicable.

* **Estética de la suite.** Los mismos componentes y tipografías que el resto de apps móviles y el catálogo único de
  100 temas de la suite (`tool/temas/generar_temas.mjs` genera `lib/shared/theme/temas_suite.dart`), sin sombras ni
  brillos y pensados para leer horas; el tema por defecto es Gabinete, el oscuro de NB Books.
* **Cinco pestañas:** Inicio, Biblioteca, Audiolibros, Buscar y Estudio, en una barra inferior sólida (sin desenfoque) con el
  mismo peso tipográfico en activo e inactivo. El avatar de la izquierda de la barra superior, con la foto o la
  inicial de la persona, abre el Perfil; el Perfil lleva a Configuración.
* **Espaciado y movimiento** salen de `NbSpace` y `NbMotion` (`lib/shared/theme/nb_tokens.dart`).
* **Lenguajes de diseño: Tonal, Suave y Nítido** (`lib/shared/theme/nb_estilo.dart`, igual que en NB Sound Mobile). Radios,
  bordes e indicadores se leen con `context.estilo`, nunca a mano, y no tocan el color. Una tarjeta es
  `context.estilo.tarjeta(c)`. Se guarda con la misma clave que el PC.
* **Organizar es una pestaña, filtrar es un chip.** Biblioteca se ordena por libros, autores, series, colecciones y
  materias; leyendo, terminados, descargados o del teléfono son filtros sobre los libros, no secciones.
* **Una vista a la vez.** Estudio elige qué enseña desde el título, con una hoja, en lugar de pestañas pequeñas.
* **Inicio propone, no repite.** Cada sección sale de la propia biblioteca y un libro aparece en una sola; lo que
  se elige al azar cambia una vez al día, no en cada vuelta a la pestaña.
* **Fichas antes que acciones.** Tocar un libro abre su ficha; leer, descargar o mandar al PC son botones de la
  ficha.
* **Lo que suena no se pierde de vista.** Con un audiolibro abierto, una barra lo acompaña encima de las pestañas en
  toda la app; el lector, a pantalla completa, no la lleva.
* **El texto sigue a la voz, no al revés.** En la vista de escucha la frase que suena se mantiene en una franja cómoda;
  si la persona desplaza el texto, deja de seguirla hasta que pida volver.
* **Lector a pantalla completa.** Bordes para pasar página, centro para los controles, pulsación larga para elegir
  texto. Las barras del lector toman el color de la página, y el pie con el capítulo y la página no tapa el texto.
* **Estados explicados.** Sin PC, sin libros o sin resultados, cada pantalla dice por qué y ofrece el botón que lo
  resuelve.
* **Portadas generadas.** Un libro sin portada muestra su título y su autoría sobre el color del tema; en miniatura,
  solo el título, recortado sin desbordarse.
* **Accesibilidad.** Los textos escalan con el tamaño de letra del sistema y los botones de solo icono llevan
  descripción.
