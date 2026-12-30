package com.nbbooks.nb_books_mobile

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager

/**
 * El ícono del lanzador: un `activity-alias` por color, y solo uno encendido.
 *
 * Cuál está puesto se le pregunta al sistema y no se guarda aparte: una copia restaurada en
 * otro teléfono diría uno que allí no está. El alias de fábrica se llama `.MainActivity`,
 * como la actividad de la 1.0, para que al actualizar no desaparezca el acceso que ya había
 * en la pantalla de inicio.
 */
object IconoDeLaApp {
    private const val DE_FABRICA = "MainActivity"
    private const val PREFIJO = "Icono_"
    private var pedido: String? = null

    /** La clave del ícono (vacía para el de fábrica), contando el que espera a salir de la app. */
    fun actual(c: Context): String = pedido ?: puesto(c)

    private fun puesto(c: Context): String =
        c.packageManager.getLaunchIntentForPackage(c.packageName)?.component?.className
            ?.substringAfterLast('.')?.takeIf { it.startsWith(PREFIJO) }?.removePrefix(PREFIJO) ?: ""

    fun pedir(clave: String) {
        if (Regex("^[a-z0-9_]{0,40}$").matches(clave)) pedido = clave
    }

    /**
     * Se llama al salir de la app: apagar el alias por el que se abrió, con ella delante, la
     * cierra de golpe. Primero se enciende el nuevo, para no quedar nunca sin ninguno.
     */
    fun aplicar(c: Context) {
        val nuevo = pedido ?: return
        pedido = null
        val previo = puesto(c)
        if (nuevo == previo) return
        runCatching {
            fijar(c, nuevo, PackageManager.COMPONENT_ENABLED_STATE_ENABLED)
            fijar(c, previo, PackageManager.COMPONENT_ENABLED_STATE_DISABLED)
        }
    }

    private fun fijar(c: Context, clave: String, estado: Int) {
        val nombre = if (clave.isEmpty()) DE_FABRICA else PREFIJO + clave
        c.packageManager.setComponentEnabledSetting(
            ComponentName(c.packageName, "${PrincipalActivity::class.java.`package`!!.name}.$nombre"),
            estado,
            PackageManager.DONT_KILL_APP,
        )
    }
}
