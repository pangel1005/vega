package com.asistente.personal

import com.asistente.personal.net.ExpensesInfo
import com.asistente.personal.net.Protocol
import com.asistente.personal.net.ServerEvent
import com.asistente.personal.state.Action
import com.asistente.personal.state.OfflineStore
import com.asistente.personal.state.UiState
import com.asistente.personal.state.reduce
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

/** Vega sin el PC: lo guardado se lee al volver a abrir y lo hecho en la calle espera en orden. */
class OfflineTest {
    @get:Rule val tmp = TemporaryFolder()

    private val tasks = """{"type":"tasks","items":[{"uid":"a","title":"Práctica 2","course":"Datos","due":1765000000}]}"""

    @Test fun lo_guardado_sobrevive_a_cerrar_la_app() {
        val dir = tmp.newFolder()
        OfflineStore(dir).save("tasks", tasks, 1_000L)
        val again = OfflineStore(dir).saved() // otra apertura
        assertEquals(tasks to 1_000L, again["tasks"])
        val event = Protocol.parse(again.getValue("tasks").first)
        assertTrue(event is ServerEvent.Tasks && event.items.single().uid == "a")
    }

    @Test fun la_cola_sale_en_orden_y_lo_que_no_salio_se_queda() {
        val store = OfflineStore(tmp.newFolder())
        assertEquals(1, store.enqueue("uno"))
        assertEquals(2, store.enqueue("dos"))
        assertEquals(3, store.enqueue("tres"))
        assertEquals(2, store.drop(1)) // se mandó uno y se cortó
        assertEquals(listOf("dos", "tres"), store.pending())
        assertEquals(0, store.drop(2))
        assertEquals(emptyList<String>(), store.pending())
    }

    @Test fun un_archivo_roto_no_impide_arrancar() {
        val dir = tmp.newFolder()
        java.io.File(dir, "pc_guardado.json").writeText("{roto")
        java.io.File(dir, "pc_pendiente.json").writeText("[roto")
        val store = OfflineStore(dir)
        assertEquals(emptyMap<String, Pair<String, Long>>(), store.saved())
        assertEquals(emptyList<String>(), store.pending())
    }

    @Test fun el_tipo_se_lee_sin_descifrar_el_mensaje() {
        assertEquals("tasks", OfflineStore.typeOf(tasks))
        assertEquals("music_level", OfflineStore.typeOf("""{"type": "music_level","level":0.4}"""))
        assertNull(OfflineStore.typeOf("""{"level":0.4}"""))
    }

    @Test fun un_gasto_en_la_calle_se_ve_ya_y_lleva_su_hora_y_su_marca() {
        var s = UiState(expenses = ExpensesInfo(total = 100.0, week = 100.0, byCategory = listOf("ocio" to 100.0)))
        s = reduce(s, Action.ExpenseOffline(250.0, "comida", 1_765_000_000))
        val e = s.expenses!!
        assertEquals(350.0, e.total, 0.0)
        assertEquals(listOf("comida" to 250.0, "ocio" to 100.0), e.byCategory)
        assertTrue(e.recent.first().id < 0) // aún sin número del PC
        val msg = JSONObject(Protocol.expenses("add", 250.0, "comida", at = 1_765_000_000, ref = "tel:0a1b2c3d-4e5f"))
        assertEquals(1_765_000_000L, msg.getLong("at"))
        assertEquals("tel:0a1b2c3d-4e5f", msg.getString("ref"))
        // Con enlace, el mensaje de siempre (sin hora ni marca: el PC antiguo los rechazaría).
        assertTrue(!JSONObject(Protocol.expenses("add", 250.0, "comida")).has("at"))
    }
}
