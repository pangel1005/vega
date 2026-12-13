package com.asistente.personal

import com.asistente.personal.net.Protocol
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

/** Editar un botón desde el teléfono: solo nombre, color y confirmación (lo que hace, nunca). */
class ActionEditTest {
    @Test fun onlyTheSafeFieldsAreSent() {
        val o = JSONObject(Protocol.actionEdit("silenciar", "  Un nombre larguísimo de verdad  ", "teal", true))
        assertEquals("action_edit", o.getString("type"))
        assertEquals("Un nombre larguísimo de v".take(24), o.getString("label"))
        assertEquals(24, o.getString("label").length)
        assertEquals("teal", o.getString("color"))
        assertEquals(true, o.getBoolean("confirm"))
        assertFalse(o.has("arg")); assertFalse(o.has("kind"))
    }
}
