package com.asistente.personal

import com.asistente.personal.net.WakeOnLan
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Encender el PC por red: el paquete mágico y que solo se mande a la red de casa. */
class WakeOnLanTest {
    @Test fun theMagicPacketIsSixFFsAndTheMacSixteenTimes() {
        val packet = WakeOnLan.packet("D8:BB:C1:09:DC:B4")!!
        assertEquals(6 + 16 * 6, packet.size)
        assertArrayEquals(ByteArray(6) { 0xFF.toByte() }, packet.copyOfRange(0, 6))
        val mac = byteArrayOf(0xD8.toByte(), 0xBB.toByte(), 0xC1.toByte(), 0x09, 0xDC.toByte(), 0xB4.toByte())
        for (i in 0 until 16) assertArrayEquals(mac, packet.copyOfRange(6 + i * 6, 12 + i * 6))
        assertArrayEquals(packet, WakeOnLan.packet("d8-bb-c1-09-dc-b4")) // con guiones y minúsculas, igual
    }

    @Test fun aBadMacGivesNothing() {
        assertNull(WakeOnLan.packet(""))
        assertNull(WakeOnLan.packet("D8:BB:C1:09:DC"))
        assertNull(WakeOnLan.packet("ZZ:BB:C1:09:DC:B4"))
    }

    @Test fun onlyHomeNetworks() {
        assertTrue(WakeOnLan.okBroadcast("10.0.0.255"))
        assertTrue(WakeOnLan.okBroadcast("192.168.1.255"))
        assertTrue(WakeOnLan.okBroadcast("172.20.255.255"))
        assertFalse(WakeOnLan.okBroadcast("8.8.8.255"))
        assertFalse(WakeOnLan.okBroadcast("172.32.0.255"))
        assertFalse(WakeOnLan.okBroadcast("10.0.0"))
        assertFalse(WakeOnLan.okBroadcast("10.0.0.300"))
    }
}
