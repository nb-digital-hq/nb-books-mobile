# ADR-013: Widgets e ícono en la pantalla de inicio

> **Estado:** Aceptado.

**Fecha:** 2026-12-29

## Contexto

NB Sound Mobile ofrece widgets y el ícono de la app en varios colores; NB Books Mobile, no. La app tiene un solo
motor de Flutter, compartido con el servicio de audio, y el servicio arranca con el primer audiolibro.

## Decisión

* **Dos widgets**, «Seguir leyendo» y «Audiolibro». Dart decide qué dicen, ya traducido y con las reglas de Inicio
  (`lib/features/widgets/widgets_inicio.dart`); Android lo guarda en sus preferencias y lo pinta
  (`android/.../widget/Widgets.kt`). El widget no lee la base ni abre conexiones.
* **Solo se manda lo que cambia a la vista**: minutos y tanto por ciento van redondeados.
* **Los botones funcionan con la app cerrada.** El receptor arranca el motor compartido sin pantalla
  (`AudioServicePlugin.getFlutterEngine`), guarda la orden y Dart la recoge al estar listo. Al abrir la app se
  encuentra ese mismo motor.
* **Un `activity-alias` por ícono**, generados con `tool/generar_iconos.py`. El de fábrica se llama `.MainActivity`,
  como la actividad de la 1.0 (ahora `PrincipalActivity`), para que al actualizar no desaparezca el acceso de la
  pantalla de inicio. El cambio se aplica al salir de la app, porque apagar el alias en uso la cierra.
* **El ícono elegido no se guarda**: se le pregunta al sistema, y así una copia restaurada no miente.
* **Las rutas de fuera** (extra `route`) pasan por una lista cerrada en Android y otra vez en Dart.

## Consecuencias

* `PrincipalActivity` no se puede renombrar sin mantener el alias `.MainActivity`.
* iOS no tiene ni widgets ni cambio de ícono; las entradas no se enseñan.
