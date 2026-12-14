package com.asistente.personal.state

import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Vega sin el PC (en la calle, sin el cable): el teléfono guarda lo último que llegó del PC de lo que sigue valiendo un
 * rato (las entregas de Moodle, los gastos del mes, la racha y los avisos), para verlo sin enlace; y una cola con lo que se
 * hizo sin enlace (apuntar un gasto, marcar una entrega hecha, encender la llama), que se manda al PC al volver.
 *
 * Son dos archivos pequeños en la carpeta privada de la app. Los mensajes se guardan tal como llegan o se mandan (JSON),
 * así al volver a abrir la app se leen con el mismo `Protocol.parse` de siempre.
 */
class OfflineStore(dir: File) {
    private val savedFile = File(dir, "pc_guardado.json")
    private val queueFile = File(dir, "pc_pendiente.json")

    /** Lo guardado: por tipo de mensaje, el mensaje y cuándo llegó (reloj del teléfono, ms desde 1970). */
    @Synchronized
    fun saved(): Map<String, Pair<String, Long>> = read(savedFile)?.let { o ->
        o.keys().asSequence().mapNotNull { k ->
            o.optJSONObject(k)?.let { e -> k to (e.optString("raw") to e.optLong("at")) }
        }.filter { it.second.first.isNotEmpty() }.toMap()
    } ?: emptyMap()

    @Synchronized
    fun save(type: String, raw: String, at: Long) {
        val o = read(savedFile) ?: JSONObject()
        o.put(type, JSONObject().put("raw", raw).put("at", at))
        write(savedFile, o.toString())
    }

    /** Lo que espera a que vuelva el PC, en orden. */
    @Synchronized
    fun pending(): List<String> = readArray(queueFile)

    @Synchronized
    fun enqueue(raw: String): Int {
        val list = readArray(queueFile) + raw
        write(queueFile, JSONArray(list).toString())
        return list.size
    }

    /** Quita los `n` primeros (ya mandados). */
    @Synchronized
    fun drop(n: Int): Int {
        val list = readArray(queueFile).drop(n)
        if (list.isEmpty()) queueFile.delete() else write(queueFile, JSONArray(list).toString())
        return list.size
    }

    private fun read(f: File): JSONObject? = try {
        if (f.exists()) JSONObject(f.readText()) else null
    } catch (_: Exception) {
        null // un archivo roto no debe impedir que la app arranque
    }

    private fun readArray(f: File): List<String> = try {
        if (!f.exists()) emptyList() else JSONArray(f.readText()).let { a -> List(a.length()) { a.getString(it) } }
    } catch (_: Exception) {
        emptyList()
    }

    /** Escribe entero en un archivo aparte y lo cambia de golpe: un corte a medias no deja el archivo roto. */
    private fun write(f: File, text: String) {
        val tmp = File(f.parentFile, f.name + ".tmp")
        tmp.writeText(text)
        if (!tmp.renameTo(f)) {
            f.delete()
            tmp.renameTo(f)
        }
    }

    companion object {
        /** Los mensajes del PC que se guardan para verlos sin enlace. */
        val KEPT = setOf("tasks", "expenses", "streak", "notifications")

        private val TYPE = Regex("\"type\"\\s*:\\s*\"(\\w+)\"")

        /** El tipo de un mensaje sin descifrarlo entero (llegan muchos por segundo con la música). */
        fun typeOf(raw: String): String? = TYPE.find(raw.take(120))?.groupValues?.get(1)
    }
}
