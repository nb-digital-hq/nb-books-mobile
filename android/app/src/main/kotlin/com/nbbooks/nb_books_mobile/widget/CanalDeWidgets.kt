package com.nbbooks.nb_books_mobile.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import com.nbbooks.nb_books_mobile.IconoDeLaApp
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel

/**
 * El canal `com.nbbooks/inicio`: lo que la app deja en la pantalla de inicio (widgets e ícono)
 * y lo que desde allí se le pide.
 *
 * Con la app cerrada, los botones del audiolibro arrancan el mismo motor de Flutter que usaría
 * al abrirse (`AudioServicePlugin.getFlutterEngine`), sin pantalla; al abrir la app se encuentra
 * ese motor y sigue por donde iba.
 */
object CanalDeWidgets {
    private var canal: MethodChannel? = null
    private var motor: FlutterEngine? = null
    private var escuchando = false
    private var pendiente: String? = null

    /** Si a este proceso lo arrancaron unos auriculares, se une a su motor en cuanto exista. */
    fun vigilar(contexto: Context) {
        val principal = Handler(Looper.getMainLooper())
        for (ms in longArrayOf(250, 1_000, 3_000, 8_000)) {
            principal.postDelayed({
                FlutterEngineCache.getInstance().get(AudioServicePlugin.getFlutterEngineId())
                    ?.let { conectar(contexto, it) }
            }, ms)
        }
    }

    fun conectar(contexto: Context, nuevo: FlutterEngine) {
        if (motor === nuevo) return
        val c = contexto.applicationContext
        motor = nuevo
        escuchando = false
        nuevo.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() {
                escuchando = false
            }

            override fun onEngineWillDestroy() {
                if (motor !== nuevo) return
                motor = null
                canal = null
                escuchando = false
            }
        })
        canal = MethodChannel(nuevo.dartExecutor.binaryMessenger, "com.nbbooks/inicio").apply {
            setMethodCallHandler { call, result ->
                @Suppress("UNCHECKED_CAST")
                val datos = call.arguments as? Map<String, Any?> ?: emptyMap()
                when (call.method) {
                    "lectura", "escucha" -> {
                        Widgets.publicar(c, call.method, datos)
                        result.success(null)
                    }
                    "tema" -> {
                        Widgets.publicarTema(c, datos)
                        result.success(null)
                    }
                    // Dart ya atiende: recoge lo que se pulsó mientras arrancaba.
                    "ordenPendiente" -> {
                        escuchando = true
                        result.success(pendiente)
                        pendiente = null
                    }
                    "icono" -> result.success(IconoDeLaApp.actual(c))
                    "ponerIcono" -> {
                        IconoDeLaApp.pedir(call.arguments as? String ?: "")
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    /** Devuelve si la app ya estaba en marcha. */
    fun mandar(contexto: Context, orden: String): Boolean {
        if (canal != null && escuchando) {
            canal?.invokeMethod("orden", orden)
            return true
        }
        pendiente = orden
        val c = contexto.applicationContext
        conectar(c, AudioServicePlugin.getFlutterEngine(c))
        return false
    }
}

/** Los botones del widget del audiolibro. No se exporta: solo los pulsa el propio widget. */
class OrdenDeWidget : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val orden = intent?.action?.takeIf { it in ORDENES } ?: return
        if (CanalDeWidgets.mandar(context, orden)) return
        // Arrancando: se retiene el proceso hasta que el servicio de audio lo sostenga.
        val espera = goAsync()
        Handler(Looper.getMainLooper()).postDelayed({ espera.finish() }, 8_000)
    }

    private companion object {
        val ORDENES = setOf("alternar", "atras", "adelante")
    }
}
