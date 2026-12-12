# Convenciones de interfaz

> **Estado:** Aplicable.

* **Estética de la suite.** Los mismos componentes y tipografías que el resto de apps móviles y el catálogo único de
  100 temas de la suite (`tool/temas/generar_temas.mjs` genera `lib/shared/theme/temas_suite.dart`), sin sombras ni
  brillos y pensados para leer horas; el tema por defecto es Gabinete, el oscuro de NB Books.
* **Cuatro pestañas:** Inicio, Biblioteca, Buscar y Estudio, en una barra inferior sólida (sin desenfoque) con el
  mismo peso tipográfico en activo e inactivo. El avatar de la izquierda de la barra superior, con la foto o la
  inicial de la persona, abre el Perfil; el Perfil lleva a Configuración.
* **Espaciado, radios y movimiento** salen de `NbSpace`, `NbRadius` y `NbMotion` (`lib/shared/theme/nb_tokens.dart`).
* **Organizar es una pestaña, filtrar es un chip.** Biblioteca se ordena por libros, autores, series, colecciones y
  materias; leyendo, terminados, descargados o del teléfono son filtros sobre los libros, no secciones.
* **Una vista a la vez.** Estudio elige qué enseña desde el título, con una hoja, en lugar de pestañas pequeñas.
* **Inicio propone, no repite.** Cada sección sale de la propia biblioteca y un libro aparece en una sola; lo que
  se elige al azar cambia una vez al día, no en cada vuelta a la pestaña.
* **Fichas antes que acciones.** Tocar un libro abre su ficha; leer, descargar o mandar al PC son botones de la
  ficha.
* **Lector a pantalla completa.** Bordes para pasar página, centro para los controles, pulsación larga para elegir
  texto. Las barras del lector toman el color de la página, y el pie con el capítulo y la página no tapa el texto.
* **Estados explicados.** Sin PC, sin libros o sin resultados, cada pantalla dice por qué y ofrece el botón que lo
  resuelve.
* **Portadas generadas.** Un libro sin portada muestra su título y su autoría sobre el color del tema; en miniatura,
  solo el título, recortado sin desbordarse.
* **Accesibilidad.** Los textos escalan con el tamaño de letra del sistema y los botones de solo icono llevan
  descripción.
