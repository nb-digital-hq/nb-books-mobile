# Ecosistema NB Hub

> **Estado:** Implementado. Contrato de NB Hub `integracion-suite.md` versión `1.1`. Módulo: `lib/features/suite/`.

NB Books Mobile no aloja un nodo de NB Mesh ni guarda claves de la suite. El vínculo de dispositivos es único para
toda la suite y lo hace NB Hub Mobile con el código QR de NB Hub (`nbmesh:v1:…`).

| Pieza | Qué hace |
|---|---|
| `suite_hub.dart` | Reconoce la invitación de NB Mesh al escanear y explica que es de NB Hub Mobile; pregunta al sistema si NB Hub Mobile está instalado y lo abre (canal `com.nbbooks/sistema`, métodos `hubInstalado` y `abrirHub`) |
| `lectura_sync.dart` | Formato del ámbito `nb.books/reading.sync`, idéntico al de NB Books en el PC (mismo vector de prueba) |
| Ajustes → NB Hub | Estado de NB Hub Mobile en el teléfono y acceso directo |
| `SuitePuente.kt` | Proveedor `com.nbbooks.nb_books_mobile.suite` con permiso de firma `…permission.SUITE`: `contrato`, `tablero` (libro, autor, progreso, repasos pendientes, copia), `destino` (siempre `local`), `orden` (`abrir` con `libro/<id>`, `buscar`), `consulta` (Spotlight por título y autor) `copias` + `openFile` de `copias/<nombre>` y `lectura` (`lectura-v1.json` para el hábito «Leer» de NB SelfCare Mobile) |
| `musica_de_lectura.dart` | Música de lectura (opcional, apagada de fábrica, ajuste `suite_musica_lectura`): pide `playlists` al proveedor `com.nbsound.nb_sound_mobile.suite` y `reproducir` con el id elegido (canal `com.nbbooks/sistema`, métodos `soundInstalado`, `soundPlaylists`, `soundReproducir`). Sin NB Sound Mobile, con «Apps de la suite» apagado (`SUITE_APPS_OFF`) o sin la firma común, se deshabilita con explicación ES/EN/PT |
| `lectura_del_dia.dart` | Escribe `puentes/lectura-v1.json` (minutos de hoy y racha, el formato del PC) cuando cambian; lo sirve `lectura` |
| `copias_suite.dart` | Copia diaria `nb.books-AAAAMMDDTHHMMSSZ.nbexport` (`VACUUM INTO`, se conservan 3) para el relevo de copias de NB Hub Mobile |

En Android la consulta usa `<queries>` con los paquetes `com.nbhub.nb_hub_mobile` y `com.nbsound.nb_sound_mobile`; para leer las listas de NB Sound Mobile se declara su permiso de firma `com.nbsound.nb_sound_mobile.permission.SUITE`. En
iOS no se puede saber si otra app está instalada sin un esquema propio publicado por ella, así que se responde que
no y no se ofrece el botón.

Solo las apps de la suite firmadas con uno de los certificados de `res/values/nb_suite_certs.xml` (permiso `signature|knownSigner`, Android 12+; cada app tiene su propia clave) pueden abrir el proveedor: NB Hub Mobile y, para `lectura`, NB SelfCare Mobile. Como Android no aplica `android:permission` a `ContentResolver.call`, `call` y `openFile` comprueban el permiso de firma dentro del proveedor y responden `SUITE_FORBIDDEN` (o `SecurityException` en `openFile`) a cualquier otra app; lee la base en solo lectura y nunca
devuelve texto de los libros ni notas. La ruta de un resultado se entrega con el extra `route` y Dart la recoge
con `rutaPendiente`.

La sincronización con NB Books del PC sigue por el [contrato con el PC](pc-contract.md). Los mensajes de `reading.sync` ya tienen su formato para cuando NB Hub Mobile los transporte.
