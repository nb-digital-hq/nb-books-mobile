package com.nbbooks.nb_books_mobile

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.ViewTreeObserver
import android.webkit.WebView
import com.nbbooks.nb_books_mobile.widget.CanalDeWidgets
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * La actividad de Flutter más lo que Android tiene que hacer por su cuenta:
 *  - instalar la versión nueva que el lado Dart ya descargó y comprobó
 *    (canal `com.nbbooks/updater`);
 *  - pasar las teclas de volumen a Dart mientras Leer en el PC está abierto
 *    (canal `com.nbbooks/teclas`), para pasar página sin mirar la pantalla;
 *  - que el proceso que pinta el lector no se quede congelado (ver
 *    [mantenerLectores]).
 * Aquí no se abre ninguna conexión.
 */
/** Paquete de NB Hub Mobile, declarado también en `<queries>` del manifiesto. */
private const val PAQUETE_NB_HUB = "com.nbhub.nb_hub_mobile"
/** Rutas que se aceptan de fuera; lib/features/suite/suite_hub.dart las vuelve a comprobar. */
private val RUTA = Regex("^/(?:(?:libro|leer)/[A-Za-z0-9_-]{1,128}|escucha|audiolibros|biblioteca)$")

private const val PAQUETE_NB_SOUND = "com.nbsound.nb_sound_mobile"
private val PROVEEDOR_NB_SOUND: Uri = Uri.parse("content://com.nbsound.nb_sound_mobile.suite")

class PrincipalActivity : AudioServiceActivity() {
    /** Ruta pedida por NB Hub Mobile (`SuitePuente`) o por un widget; Dart la recoge una vez. */
    private var rutaPendiente: String? = null

    private fun tomarRuta(i: Intent?) {
        i?.getStringExtra("route")?.takeIf { RUTA.matches(it) }
            ?.let { rutaPendiente = it }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        tomarRuta(intent)
    }

    private var updater: AppUpdater? = null
    private var teclas: MethodChannel? = null
    private var lector: MethodChannel? = null

    // Solo mientras la pantalla de control lo pide: el resto del tiempo el
    // volumen hace lo de siempre.
    private var capturarVolumen = false

    private val alCambiarLaVista = ViewTreeObserver.OnGlobalLayoutListener {
        mantenerLectores(window.decorView)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        tomarRuta(intent)
        super.onCreate(savedInstanceState)
        window.decorView.viewTreeObserver.addOnGlobalLayoutListener(alCambiarLaVista)
    }

    /**
     * El WebView del lector nace antes de estar a la vista, y mientras no se ve
     * Android rebaja su proceso de pintado a "en caché". Algunos fabricantes
     * congelan esos procesos y no los despiertan al aparecer la vista: la página
     * se quedaba en blanco hasta cerrar la app. Con la prioridad fija, el
     * proceso sigue la importancia de la app y no la de la vista. Dart no carga
     * la página hasta que llega `vista` por `com.nbbooks/lector`: así el proceso
     * nace ya con esta prioridad y no hay un momento en que se pueda congelar.
     */
    private fun mantenerLectores(v: View) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        if (v is WebView) {
            if (v.getTag(R.id.prioridad_fijada) == null) {
                v.setRendererPriorityPolicy(WebView.RENDERER_PRIORITY_IMPORTANT, false)
                v.setTag(R.id.prioridad_fijada, true)
                lector?.invokeMethod("vista", null)
            }
            return
        }
        if (v is ViewGroup) {
            for (i in 0 until v.childCount) mantenerLectores(v.getChildAt(i))
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        CanalDeWidgets.conectar(this, flutterEngine)
        val u = AppUpdater(this)
        updater = u
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.nbbooks/updater")
            .setMethodCallHandler(u)
        val t = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.nbbooks/teclas")
        t.setMethodCallHandler { call, result ->
            when (call.method) {
                "capturarVolumen" -> {
                    capturarVolumen = call.arguments as? Boolean ?: false
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        teclas = t
        lector = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.nbbooks/lector")
        // Camino a los ajustes de la app cuando se negó un permiso (cámara del QR).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.nbbooks/sistema")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "abrirAjustes" -> result.success(
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.fromParts("package", packageName, null),
                                ),
                            )
                            true
                        } catch (_: Exception) {
                            false
                        },
                    )
                    // NB Hub Mobile hace el vínculo único de NB Mesh para toda la suite.
                    "hubInstalado" -> result.success(
                        packageManager.getLaunchIntentForPackage(PAQUETE_NB_HUB) != null,
                    )
                    "rutaPendiente" -> {
                        result.success(rutaPendiente)
                        rutaPendiente = null
                    }
                    "abrirHub" -> result.success(
                        packageManager.getLaunchIntentForPackage(PAQUETE_NB_HUB)?.let {
                            // Con la invitación leída, NB Hub Mobile la recoge y vincula
                            // (extra `nb.mesh.uri` del contrato de la suite).
                            (call.argument<String>("uri"))
                                ?.takeIf { u -> u.startsWith("nbmesh:v1:") && u.length <= 4096 }
                                ?.let { u -> it.putExtra("nb.mesh.uri", u) }
                            try {
                                startActivity(it)
                                true
                            } catch (_: Exception) {
                                false
                            }
                        } ?: false,
                    )
                    // Música de lectura: proveedor `.suite` de NB Sound Mobile (permiso de firma).
                    "soundInstalado" -> result.success(
                        packageManager.getLaunchIntentForPackage(PAQUETE_NB_SOUND) != null,
                    )
                    "soundPlaylists" -> Thread {
                        val r = llamarSound("playlists", null)
                        runOnUiThread { result.success(r) }
                    }.start()
                    "soundReproducir" -> {
                        val id = call.argument<String>("id")
                            ?.takeIf { Regex("^(pc|local):\\d{1,18}$").matches(it) }
                        if (id == null) {
                            result.success(mapOf("error" to "SUITE_BAD_ARGUMENT"))
                        } else {
                            Thread {
                                val r = llamarSound("reproducir", id)
                                runOnUiThread { result.success(r) }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent): Boolean {
        if (capturarVolumen &&
            (keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)
        ) {
            teclas?.invokeMethod("volumen", if (keyCode == KeyEvent.KEYCODE_VOLUME_DOWN) 1 else -1)
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onKeyUp(keyCode: Int, event: KeyEvent): Boolean {
        // Sin esto, soltar la tecla mostraría el control de volumen del sistema.
        if (capturarVolumen &&
            (keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)
        ) {
            return true
        }
        return super.onKeyUp(keyCode, event)
    }

    // La app se abre por el alias de su ícono y no por enlaces.
    override fun shouldHandleDeeplinking(): Boolean = false

    override fun onStop() {
        IconoDeLaApp.aplicar(this)
        super.onStop()
    }

    override fun onDestroy() {
        window.decorView.viewTreeObserver.removeOnGlobalLayoutListener(alCambiarLaVista)
        updater?.dispose()
        updater = null
        teclas = null
        lector = null
        super.onDestroy()
    }

    /** Llama a un método del proveedor de NB Sound Mobile; devuelve `{json}` o `{error}`. */
    private fun llamarSound(metodo: String, arg: String?): Map<String, String?> = try {
        val b = contentResolver.call(PROVEEDOR_NB_SOUND, metodo, arg, null)
        when {
            b == null -> mapOf("error" to "SUITE_NO_APP")
            b.getString("error") != null -> mapOf("error" to b.getString("error"))
            else -> mapOf("json" to (b.getString("json") ?: "[]").take(256 * 1024))
        }
    } catch (_: SecurityException) {
        mapOf("error" to "SUITE_PERMISSION")
    } catch (_: Exception) {
        mapOf("error" to "SUITE_NO_APP")
    }
}
