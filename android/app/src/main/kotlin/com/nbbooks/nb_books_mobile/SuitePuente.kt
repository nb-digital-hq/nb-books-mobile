package com.nbbooks.nb_books_mobile

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.net.Uri
import android.os.Bundle
import android.os.ParcelFileDescriptor
import com.nbbooks.nb_books_mobile.widget.CanalDeWidgets
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Puente local con NB Hub Mobile (contrato de integración de la suite 1.1).
 *
 * Solo lo abre una app firmada con la misma llave que NB Books Mobile (permiso
 * `signature`). No abre red: NB Hub Mobile lleva estos datos al PC por NB Mesh.
 * Lee la base de la app en solo lectura y nunca devuelve texto de los libros ni notas.
 *
 * Métodos de `ContentResolver.call`:
 * - `contrato`: versión, ámbitos y acciones.
 * - `tablero`: la instantánea `nb.books` (libro, autor, progreso, repasos pendientes).
 * - `destino`: siempre `local`: NB Books Mobile no publica una sesión de medios.
 * - `orden`: `abrir` (con `ruta` `libro/<id>` opcional) y `buscar` (abre la app).
 * - `consulta`: Spotlight por título y autor.
 * - `copias`: copias automáticas; `openFile` de `copias/<nombre>` en solo lectura.
 * - `lectura`: `lectura-v1.json` (minutos de hoy y racha) para el hábito «Leer» de
 *   NB SelfCare Mobile; lo escribe Dart (lib/features/suite/lectura_del_dia.dart).
 */
class SuitePuente : ContentProvider() {

    // Se crea con el proceso, lo arranque quien lo arranque.
    override fun onCreate(): Boolean {
        context?.let { CanalDeWidgets.vigilar(it) }
        return true
    }

    override fun call(method: String, arg: String?, extras: Bundle?): Bundle {
        val c = context ?: return error("SUITE_NO_CONTEXT")
        // `call` no lo cubre android:permission del proveedor: se exige aquí.
        if (!permitido(c)) return error("SUITE_FORBIDDEN")
        return when (method) {
            "contrato" -> ok(contrato())
            "tablero" -> ok(tablero(c).toString())
            "destino" -> ok(JSONObject().put("destino", "local").toString())
            "orden" -> orden(c, arg ?: "", extras)
            "consulta" -> ok(consulta(c, arg ?: "", extras?.getInt("limite", 20) ?: 20).toString())
            "copias" -> ok(listarCopias(c).toString())
            "lectura" -> lectura(c)?.let { ok(it) } ?: error("SUITE_NO_DATA")
            else -> error("SUITE_UNKNOWN_METHOD")
        }
    }

    private fun base(c: Context) = File(c.filesDir.parentFile, "app_flutter/nb_books.sqlite")

    private fun <T> leer(c: Context, f: (SQLiteDatabase) -> T): T? {
        val b = base(c)
        if (!b.exists()) return null
        return runCatching {
            SQLiteDatabase.openDatabase(b.path, null, SQLiteDatabase.OPEN_READONLY).use(f)
        }.getOrNull()
    }

    private fun autores(json: String?): String = runCatching {
        val a = JSONArray(json ?: "[]")
        (0 until a.length()).joinToString(", ") { a.getString(it) }
    }.getOrDefault("")

    private fun tablero(c: Context): JSONObject {
        val datos = JSONObject()
        leer(c) { db ->
            db.rawQuery(
                "SELECT e.titulo, e.autores, p.progresion FROM posiciones p " +
                    "JOIN ediciones e ON e.id = p.edicion ORDER BY p.actualizado_en DESC LIMIT 1",
                null,
            ).use { cur ->
                if (cur.moveToFirst()) {
                    datos.put("libro", cur.getString(0))
                    datos.put("autor", autores(cur.getString(1)))
                    datos.put("progreso", if (cur.isNull(2)) 0.0 else cur.getDouble(2).coerceIn(0.0, 1.0))
                }
            }
            db.rawQuery(
                "SELECT count(*) FROM tarjetas WHERE vence_en <= strftime('%Y-%m-%dT%H:%M:%fZ','now')",
                null,
            ).use { cur -> if (cur.moveToFirst()) datos.put("repasosPendientes", cur.getInt(0)) }
        }
        ultimaCopia(c)?.let { datos.put("copia", JSONObject().put("ultima", it).put("frecuencia", "diaria")) }
        return JSONObject()
            .put("app", "nb.books")
            .put("revision", 0)
            .put("actualizado", System.currentTimeMillis() / 1000)
            .put("datos", datos)
            .put("acciones", JSONArray(ACCIONES))
    }

    private fun orden(c: Context, accion: String, extras: Bundle?): Bundle {
        val i = Intent(c, PrincipalActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        when (accion) {
            "abrir" -> rutaSegura(extras?.getString("ruta"))?.let { i.putExtra("route", it) }
            // NB Books Mobile no tiene una ruta de búsqueda con texto: se abre la app,
            // y la búsqueda de la suite ya llega resuelta por `consulta`.
            "buscar" -> {
                val t = extras?.getString("texto")?.trim()
                if (t.isNullOrEmpty()) return error("SUITE_BAD_ARGUMENT")
            }
            else -> return error("SUITE_ACTION_NOT_ANNOUNCED")
        }
        c.startActivity(i)
        return ok("{}")
    }

    /** Rutas de Spotlight: `libro/<id>`. */
    private fun rutaSegura(ruta: String?): String? {
        val m = Regex("^libro/([A-Za-z0-9_-]{1,128})$").find(ruta ?: return null) ?: return null
        return "/libro/${m.groupValues[1]}"
    }

    private fun consulta(c: Context, texto: String, limite: Int): JSONArray {
        val salida = JSONArray()
        val t = texto.trim().take(80)
        if (t.isEmpty()) return salida
        val patron = "%" + t.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"
        leer(c) { db ->
            db.rawQuery(
                "SELECT id, titulo, autores FROM ediciones " +
                    "WHERE titulo LIKE ? ESCAPE '\\' OR autores LIKE ? ESCAPE '\\' " +
                    "ORDER BY (titulo LIKE ? ESCAPE '\\') DESC, titulo LIMIT ?",
                arrayOf(patron, patron, patron, limite.coerceIn(1, 50).toString()),
            ).use { cur ->
                while (cur.moveToNext()) {
                    val titulo = cur.getString(1) ?: continue
                    salida.put(
                        JSONObject()
                            .put("app", "nb.books")
                            .put("tipo", "libro")
                            .put("titulo", titulo.take(200))
                            .put("detalle", autores(cur.getString(2)).take(200))
                            .put("accion", "libro/${cur.getString(0)}")
                            .put("puntuacion", if (titulo.contains(t, ignoreCase = true)) 0.9 else 0.7),
                    )
                }
            }
        }
        return salida
    }

    /** `lectura-v1.json` tal cual, si existe y cabe en el límite del contrato (64 KiB). */
    private fun lectura(c: Context): String? {
        val f = File(c.filesDir.parentFile, "app_flutter/puentes/lectura-v1.json")
        if (!f.isFile || f.length() > 64 * 1024) return null
        return runCatching { f.readText() }.getOrNull()
    }

    // --- Copias automáticas (las crea Dart: lib/features/suite/copias_suite.dart) ---

    private fun carpetaCopias(c: Context) = File(c.filesDir.parentFile, "app_flutter/copias")

    private fun copias(c: Context) =
        carpetaCopias(c).listFiles()?.filter { nombreValido(it.name) }?.sortedBy { it.name } ?: emptyList()

    private fun ultimaCopia(c: Context): Long? = copias(c).lastOrNull()?.lastModified()?.div(1000)

    private fun listarCopias(c: Context): JSONArray {
        val a = JSONArray()
        copias(c).forEach { a.put(JSONObject().put("nombre", it.name).put("bytes", it.length())) }
        return a
    }

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor? {
        val c = context ?: return null
        if (!permitido(c)) throw SecurityException("SUITE_FORBIDDEN")
        if (mode != "r") return null
        val seg = uri.pathSegments
        if (seg.size != 2 || seg[0] != "copias" || !nombreValido(seg[1])) return null
        val f = File(carpetaCopias(c), seg[1])
        if (!f.isFile) return null
        return ParcelFileDescriptor.open(f, ParcelFileDescriptor.MODE_READ_ONLY)
    }

    /** Solo apps firmadas con la llave de la suite (permiso de firma `…permission.SUITE`). */
    private fun permitido(c: Context): Boolean =
        c.checkCallingOrSelfPermission(PERMISO_SUITE) == PackageManager.PERMISSION_GRANTED

    override fun query(u: Uri, p: Array<out String>?, s: String?, a: Array<out String>?, o: String?): Cursor? = null
    override fun getType(uri: Uri): String? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, s: String?, a: Array<out String>?): Int = 0
    override fun update(uri: Uri, v: ContentValues?, s: String?, a: Array<out String>?): Int = 0

    companion object {
        const val PERMISO_SUITE = "com.nbbooks.nb_books_mobile.permission.SUITE"
        val ACCIONES = listOf("abrir", "buscar")

        fun nombreValido(n: String) = Regex("^nb\\.books-\\d{8}T\\d{6}Z\\.nbexport$").matches(n)

        private fun ok(json: String) = Bundle().apply { putString("json", json) }
        private fun error(codigo: String) = Bundle().apply { putString("error", codigo) }

        private fun contrato(): String = JSONObject()
            .put("app", "nb.books")
            .put("contrato", "1.1")
            .put("modulos", JSONArray(listOf("copias")))
            .put("ambitos", JSONArray(listOf("nb.hub/mesh.presence", "nb.books/reading.sync")))
            .put("acciones", JSONArray(ACCIONES))
            .toString()
    }
}
