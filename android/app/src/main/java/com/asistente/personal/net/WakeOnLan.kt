package com.asistente.personal.net

/**
 * Encender el PC por red (Wake on LAN): el «paquete mágico» son 6 bytes 0xFF y la MAC de la tarjeta 16 veces.
 * El PC le dice al teléfono su MAC y la difusión de la red de casa mientras están conectados; con el PC apagado,
 * el teléfono lo manda por el Wi-Fi.
 */
object WakeOnLan {
    private val MAC = Regex("^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$")

    /** El paquete mágico para esa MAC, o null si la MAC no es válida. */
    fun packet(mac: String): ByteArray? {
        if (!MAC.matches(mac)) return null
        val bytes = mac.split(':', '-').map { it.toInt(16).toByte() }
        return ByteArray(6) { 0xFF.toByte() } + List(16) { bytes }.flatten().toByteArray()
    }

    /** ¿Es una difusión IPv4 de una red privada (la de casa)? Así no se manda nada fuera. */
    fun okBroadcast(address: String): Boolean {
        val parts = address.split('.').map { it.toIntOrNull() ?: return false }
        if (parts.size != 4 || parts.any { it !in 0..255 }) return false
        return parts[0] == 10 || (parts[0] == 192 && parts[1] == 168) || (parts[0] == 172 && parts[1] in 16..31)
    }
}
