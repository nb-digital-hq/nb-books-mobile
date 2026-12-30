package com.nbbooks.nb_books_mobile.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import com.nbbooks.nb_books_mobile.PrincipalActivity
import com.nbbooks.nb_books_mobile.R
import java.io.File

/** «Seguir leyendo»: el último libro empezado, cuánto se lleva y continuar. */
class LecturaWidget : WidgetDeLibro("lectura")

/** «Audiolibro»: lo que suena o lo último que se dejó a medias, con sus controles. */
class EscuchaWidget : WidgetDeLibro("escucha")

/** Lo común de los dos: se repintan enteros al pedirlo el sistema o al cambiar de tamaño. */
abstract class WidgetDeLibro(private val cual: String) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        Widgets.pintar(context, manager, cual, ids)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, opciones: Bundle) =
        Widgets.pintar(context, manager, cual, intArrayOf(id))
}

/**
 * Pinta los widgets con lo último que mandó Dart (lib/features/widgets/): los textos llegan ya
 * en el idioma de la app y los colores son los de su tema. Todo queda en las preferencias
 * privadas de la app; aquí no se lee la base ni se abre ninguna conexión.
 */
object Widgets {
    private val TEXTOS = listOf("rotulo", "titulo", "linea", "dato", "portada", "ruta", "boton")
    private val COLORES = mapOf(
        "fondo" to R.color.widget_fondo,
        "alta" to R.color.widget_alta,
        "texto" to R.color.widget_texto,
        "texto2" to R.color.widget_texto2,
        "acento" to R.color.widget_acento,
        "tinta" to R.color.widget_tinta,
    )

    private fun prefs(c: Context): SharedPreferences =
        c.getSharedPreferences("nb_books_widgets", Context.MODE_PRIVATE)

    /** Guarda lo que enseña el widget [cual] y lo repinta. */
    fun publicar(c: Context, cual: String, datos: Map<String, Any?>) {
        val e = prefs(c).edit()
        for (t in TEXTOS) e.putString("$cual.$t", datos[t] as? String)
        e.putInt("$cual.avance", (datos["avance"] as? Int ?: 0).coerceIn(0, 100))
            .putBoolean("$cual.sonando", datos["sonando"] == true)
            .putBoolean("$cual.vacio", datos["vacio"] == true)
            .apply()
        repintar(c, cual)
    }

    fun publicarTema(c: Context, tema: Map<String, Any?>) {
        val e = prefs(c).edit()
        for (k in COLORES.keys) (tema[k] as? Number)?.let { e.putInt("tema.$k", it.toInt()) }
        e.apply()
        repintar(c, "lectura")
        repintar(c, "escucha")
    }

    private fun repintar(c: Context, cual: String) {
        val manager = AppWidgetManager.getInstance(c) ?: return
        val clase = if (cual == "lectura") LecturaWidget::class.java else EscuchaWidget::class.java
        val ids = manager.getAppWidgetIds(ComponentName(c, clase))
        if (ids.isNotEmpty()) pintar(c, manager, cual, ids)
    }

    fun pintar(c: Context, manager: AppWidgetManager, cual: String, ids: IntArray) {
        val p = prefs(c)
        // Recién añadido y sin haber abierto la app: queda la vista de ejemplo, que la abre al tocarla.
        val sinDatos = !p.contains("$cual.titulo")
        val color = COLORES.mapValues { (k, r) -> p.getInt("tema.$k", c.getColor(r)) }
        val portada = portada(p.getString("$cual.portada", null))
        val vacio = sinDatos || p.getBoolean("$cual.vacio", false)
        for (id in ids) {
            val v = RemoteViews(c.packageName, if (cual == "lectura") R.layout.widget_lectura else R.layout.widget_escucha)
            fun tinte(vista: Int, k: String, alfa: Int = 255) {
                v.setInt(vista, "setColorFilter", color.getValue(k))
                v.setInt(vista, "setImageAlpha", alfa)
            }
            fun texto(vista: Int, k: String, col: String) {
                val t = p.getString("$cual.$k", null).orEmpty()
                if (!sinDatos) v.setTextViewText(vista, t)
                v.setViewVisibility(vista, if (t.isEmpty() && !sinDatos) View.GONE else View.VISIBLE)
                v.setTextColor(vista, color.getValue(col))
            }
            tinte(R.id.w_fondo, "fondo")
            tinte(R.id.w_pista, "alta")
            tinte(R.id.w_avance, "acento")
            tinte(R.id.w_disco, "acento")
            tinte(R.id.w_icono, "tinta")
            texto(R.id.w_titulo, "titulo", "texto")
            texto(R.id.w_linea, "linea", "texto2")
            texto(R.id.w_dato, "dato", "texto2")
            v.setInt(R.id.w_avance, "setImageLevel", p.getInt("$cual.avance", 0) * 100)
            val barra = if (vacio) View.INVISIBLE else View.VISIBLE
            v.setViewVisibility(R.id.w_pista, barra)
            v.setViewVisibility(R.id.w_avance, barra)
            if (portada != null) {
                v.setImageViewBitmap(R.id.w_portada, redondear(portada, 240, 360, 30f))
                val (ancho, alto) = tamano(c, manager, id)
                v.setImageViewBitmap(R.id.w_ambiente, ambiente(portada, ancho, alto, 28f * ancho / tamanoDp(c, manager, id).first))
                v.setInt(R.id.w_ambiente, "setImageAlpha", 64)
                v.setViewVisibility(R.id.w_ambiente, View.VISIBLE)
            } else {
                v.setImageViewBitmap(R.id.w_portada, portadaVacia(c, color.getValue("alta"), color.getValue("acento")))
                v.setViewVisibility(R.id.w_ambiente, View.GONE)
            }

            val ruta = p.getString("$cual.ruta", null)
            val base = if (cual == "lectura") 10 else 20
            v.setOnClickPendingIntent(R.id.w_raiz, abrir(c, ruta, base))
            p.getString("$cual.boton", null)?.let { v.setContentDescription(R.id.w_boton, it) }
            if (cual == "lectura") {
                texto(R.id.w_rotulo, "rotulo", "acento")
                v.setOnClickPendingIntent(R.id.w_boton, abrir(c, ruta, base))
            } else {
                val suena = p.getBoolean("$cual.sonando", false)
                v.setImageViewResource(R.id.w_icono, if (suena) R.drawable.ic_widget_pause else R.drawable.ic_widget_play)
                val saltos = if (vacio) View.INVISIBLE else View.VISIBLE
                v.setViewVisibility(R.id.w_atras, saltos)
                v.setViewVisibility(R.id.w_adelante, saltos)
                tinte(R.id.w_atras_icono, "texto")
                tinte(R.id.w_adelante_icono, "texto")
                v.setTextColor(R.id.w_atras_n, color.getValue("texto"))
                v.setTextColor(R.id.w_adelante_n, color.getValue("texto"))
                v.setOnClickPendingIntent(R.id.w_boton, if (vacio) abrir(c, ruta, base) else mandar(c, "alternar"))
                v.setOnClickPendingIntent(R.id.w_atras, mandar(c, "atras"))
                v.setOnClickPendingIntent(R.id.w_adelante, mandar(c, "adelante"))
            }
            ajustar(c, v, cual, vacio, tamanoDp(c, manager, id))
            manager.updateAppWidget(id, v)
        }
    }

    /**
     * Deja solo lo que cabe en [tamano] dp (ancho y alto): un botón cortado es peor que ninguno. Las alturas
     * son las de los layouts, y los textos crecen con el tamaño de letra del teléfono.
     */
    private fun ajustar(c: Context, v: RemoteViews, cual: String, vacio: Boolean, tamano: Pair<Float, Float>) {
        val (ancho, alto) = tamano
        val letra = c.resources.configuration.fontScale
        fun cabe(fijo: Int, textos: Int) = alto >= fijo + textos * letra
        fun quitar(vararg vistas: Int) = vistas.forEach { v.setViewVisibility(it, View.GONE) }
        if (cual == "lectura") {
            v.setInt(R.id.w_titulo, "setMaxLines", if (cabe(80, 76)) 2 else 1)
            // Sin botón no se pierde nada: todo el widget abre el libro.
            if (!cabe(80, 55)) quitar(R.id.w_boton)
            if (!cabe(36, 71)) quitar(R.id.w_rotulo)
            if (!cabe(34, 55)) quitar(R.id.w_linea)
            return
        }
        val holgado = cabe(84, 54)
        val lado = dp(c, 14)
        val borde = if (holgado) lado else dp(c, 8)
        // Los tres botones (44 cada uno y 6 entre ellos) van antes que la portada: en un widget
        // estrecho se cortaban los de saltar.
        val bordeDp = if (holgado) 14 else 8
        val libre = ancho - 42 - minOf(104f, (alto - 2 * bordeDp) * 2 / 3)
        val conPortada = vacio || libre >= 144
        v.setViewVisibility(R.id.w_portada, if (conPortada) View.VISIBLE else View.GONE)
        v.setViewPadding(R.id.w_cuerpo, if (conPortada) lado else 0, borde, lado, borde)
        if (conPortada && libre < 160) quitar(R.id.w_hueco_a, R.id.w_hueco_b)
        // Sin audiolibro lo que importa es la frase que dice qué hacer, no el avance.
        if (!holgado && !(vacio && cabe(66, 38))) quitar(R.id.w_linea)
        if (vacio || !cabe(71, 36)) quitar(R.id.w_tiempo)
    }

    private fun dp(c: Context, n: Int): Int = (n * c.resources.displayMetrics.density).toInt()

    private const val FIJO = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    private fun abrir(c: Context, ruta: String?, codigo: Int): PendingIntent {
        val i = Intent(c, PrincipalActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        if (ruta != null) i.putExtra("route", ruta)
        return PendingIntent.getActivity(c, codigo, i, FIJO)
    }

    private fun mandar(c: Context, orden: String): PendingIntent =
        PendingIntent.getBroadcast(c, 0, Intent(c, OrdenDeWidget::class.java).setAction(orden), FIJO)

    private fun portada(ruta: String?): Bitmap? {
        if (ruta == null || !File(ruta).isFile) return null
        return runCatching {
            val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(ruta, o)
            var n = 1
            while (o.outWidth / (n * 2) >= 240 && o.outHeight / (n * 2) >= 360) n *= 2
            BitmapFactory.decodeFile(ruta, BitmapFactory.Options().apply { inSampleSize = n })
        }.getOrNull()
    }

    /** Rellena [ancho] por [alto] sin deformar la portada y con las esquinas redondas. */
    private fun redondear(src: Bitmap, ancho: Int, alto: Int, radio: Float): Bitmap {
        val salida = Bitmap.createBitmap(ancho, alto, Bitmap.Config.ARGB_8888)
        val escala = maxOf(ancho / src.width.toFloat(), alto / src.height.toFloat())
        val m = Matrix().apply {
            setScale(escala, escala)
            postTranslate((ancho - src.width * escala) / 2, (alto - src.height * escala) / 2)
        }
        val pintura = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
            shader = BitmapShader(src, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply { setLocalMatrix(m) }
        }
        Canvas(salida).drawRoundRect(RectF(0f, 0f, ancho.toFloat(), alto.toFloat()), radio, radio, pintura)
        return salida
    }

    private fun portadaVacia(c: Context, fondo: Int, acento: Int): Bitmap {
        val salida = Bitmap.createBitmap(240, 360, Bitmap.Config.ARGB_8888)
        val lienzo = Canvas(salida)
        lienzo.drawRoundRect(RectF(0f, 0f, 240f, 360f), 30f, 30f, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = fondo })
        c.getDrawable(R.drawable.ic_widget_libro)?.mutate()?.let {
            it.setBounds(72, 132, 168, 228)
            it.setTint(acento)
            it.draw(lienzo)
        }
        return salida
    }

    /** La portada muy reducida y ampliada: un desenfoque barato para el fondo. */
    private fun ambiente(src: Bitmap, ancho: Int, alto: Int, radio: Float): Bitmap =
        redondear(
            Bitmap.createScaledBitmap(Bitmap.createScaledBitmap(src, 12, 12, true), ancho, alto, true),
            ancho, alto, radio,
        )

    /** Lienzo del ambiente con las proporciones del widget; 360 px bastan para un desenfoque. */
    private fun tamano(c: Context, manager: AppWidgetManager, id: Int): Pair<Int, Int> {
        val (ancho, alto) = tamanoDp(c, manager, id)
        return Pair(360, (360 * alto / ancho).toInt().coerceIn(60, 720))
    }

    /** En vertical, ancho mínimo y alto máximo; girado, al revés. */
    private fun tamanoDp(c: Context, manager: AppWidgetManager, id: Int): Pair<Float, Float> {
        val o = manager.getAppWidgetOptions(id)
        val girado = c.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        val ancho = o.getInt(if (girado) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val alto = o.getInt(if (girado) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
        return if (ancho > 0 && alto > 0) Pair(ancho.toFloat(), alto.toFloat()) else Pair(250f, 110f)
    }
}
