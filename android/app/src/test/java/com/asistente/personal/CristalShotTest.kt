package com.asistente.personal

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import com.asistente.personal.net.AssistantState
import com.asistente.personal.net.DeckAction
import com.asistente.personal.net.GameInfo
import com.asistente.personal.net.LinkStatus
import com.asistente.personal.net.MediaInfo
import com.asistente.personal.net.Telemetry
import com.asistente.personal.net.Upcoming
import com.asistente.personal.state.CameraInfo
import com.asistente.personal.state.Message
import com.asistente.personal.state.PendingConfirm
import com.asistente.personal.state.Role
import com.asistente.personal.state.UiState
import com.asistente.personal.ui.ScreenActions
import com.asistente.personal.ui.ScreenModel
import com.asistente.personal.ui.VegaScreen
import com.asistente.personal.ui.accentOf
import com.asistente.personal.ui3.Aspect
import com.github.takahirom.roborazzi.captureRoboImage
import org.junit.After
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/**
 * El aspecto «Cristal» (inspirado en iOS), dibujado con el tamaño y la densidad reales del Redmi 15C (800 × 360 dp a
 * 320 ppp). Guarda las imágenes en app/build/capturas/ con el prefijo C_.
 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [35], qualifiers = "w800dp-h360dp-land-xhdpi")
class CristalShotTest {
    @get:Rule val compose = createComposeRule()

    @Before fun cristal() {
        Aspect.cristal = true
    }

    @After fun back() {
        Aspect.cristal = false
    }

    private val quick = listOf(
        DeckAction("spotify", "Spotify", "", "app", "green", false, quick = true),
        DeckAction("apagar", "Apagar PC", "", "power", "red", true, quick = true, power = "shutdown"),
        DeckAction("grabar", "Grabar", "", "record", "red", false, quick = true),
        DeckAction("discord", "Discord", "", "app", "orange", false, quick = true),
        DeckAction("play", "Play / pausa", "", "play", "orange", false, quick = true),
        DeckAction("silencio", "Silenciar", "", "mute", "orange", false, quick = true),
    )
    private val more = listOf(
        DeckAction("reiniciar", "Reiniciar", "", "restart", "red", true, power = "restart"),
        DeckAction("suspender", "Suspender", "", "sleep", "amber", false, power = "sleep"),
        DeckAction("bloquear", "Bloquear", "", "lock", "amber", false, power = "lock"),
        DeckAction("captura", "Captura", "", "screenshot", "teal", false),
        DeckAction("vol_mas", "Subir volumen", "", "volume-up", "teal", false),
        DeckAction("vol_menos", "Bajar volumen", "", "volume-down", "teal", false),
    )
    private val rest = Telemetry(
        cpu = 21, ramUsed = 23.6, ramTotal = 31.9, gpuTemp = 62, gpuUtil = 12, vramUsed = 7.0, vramTotal = 8.0,
        upcoming = listOf(
            Upcoming("timer", "temporizador de 5 minutos", 299),
            Upcoming("reminder", "llamar a mamá", 3600),
            Upcoming("reminder", "sacar la basura", 7200),
        ),
    )
    private val playing = Telemetry(cpu = 34, ramUsed = 23.6, ramTotal = 31.9, gpuTemp = 71, gpuUtil = 96, vramUsed = 6.4, vramTotal = 8.0)
    private val base = UiState(
        actions = quick + more, link = LinkStatus.OPEN, assistant = "Vega", model = "qwen3.5:4b",
        messages = listOf(
            Message(1, Role.USER, "¿Cómo está el PC?"),
            Message(2, Role.ASSISTANT, "El PC va bien: procesador al 21 %, la gráfica a 62 grados y con 7 de 8 GB ocupados."),
        ),
        telemetry = rest, telemetryAt = 1_000, camera = CameraInfo(true, false, "front"),
    )
    private val song = MediaInfo(
        app = "Spotify", title = "Costa Azul", artist = "Luces de Neón", album = "Verano Eléctrico",
        playing = true, position = 197.0, duration = 293.9, art = "abc", canPrevious = true, canNext = true,
    )
    private val game = GameInfo(
        key = "steam:730", name = "Counter-Strike 2", source = "Steam", played = 3_900.0, hours = 1_240.5, sizeGb = 33.6,
        art = "steam-730", summary = "", genres = listOf("Acción"), developer = "Valve", released = "21 AGO 2012", rating = 86,
        tags = listOf("Multijugador"),
    )
    private val notes = listOf(
        com.asistente.personal.net.PcNote(1, "WhatsApp", "Marta", "¿Cenamos hoy fuera?", 990.0, "wa"),
        com.asistente.personal.net.PcNote(2, "Discord", "Leo", "Entra a la sala de voz", 600.0, "dc"),
        com.asistente.personal.net.PcNote(3, "Correo", "Banco", "Tu extracto ya está disponible", 100.0, "ml"),
    )

    private fun art(from: Int, to: Int): ImageBitmap = android.graphics.Bitmap.createBitmap(300, 300, android.graphics.Bitmap.Config.ARGB_8888).also { bmp ->
        val paint = android.graphics.Paint().apply {
            shader = android.graphics.LinearGradient(0f, 0f, 300f, 300f, from, to, android.graphics.Shader.TileMode.CLAMP)
        }
        android.graphics.Canvas(bmp).drawRect(0f, 0f, 300f, 300f, paint)
    }.asImageBitmap()

    private fun model(ui: UiState = base, night: Boolean = false) = ScreenModel(
        ui = ui, clock = if (night) "21:48" else "14:05", date = "jueves 22 oct", state = AssistantState.IDLE, listening = true, micOn = true,
        battery = 91, charging = false, updateAvailable = false, hasToken = true, pulse = 0, pulseAmount = 0.9f, nowMs = 1_000, appVersion = 430000,
        wallMs = 1_000_000L,
    )

    private fun music(night: Boolean): ScreenModel {
        val a = art(0xFF6A3DE8.toInt(), 0xFF2EC5FF.toInt())
        return model(base.copy(media = song, mediaAt = 1_000), night).copy(mediaArt = a, mediaAccent = accentOf(a), clockMs = { 1_000 })
    }

    private fun gaming(night: Boolean) = model(base.copy(telemetry = playing, game = game, gameAt = 1_000), night)
        .copy(gameArt = art(0xFFE0455B.toInt(), 0xFF3A0F2A.toInt()), gameAccent = Color(0xFFE0455B), clockMs = { 91_000 })

    private fun shot(name: String, m: ScreenModel, afterMs: Long = 2_000, tap: String? = null) {
        compose.mainClock.autoAdvance = false
        compose.setContent { VegaScreen(m, ScreenActions()) }
        compose.mainClock.advanceTimeBy(afterMs)
        if (tap != null) {
            compose.onNodeWithTag(tap).performClick()
            compose.mainClock.advanceTimeBy(1_500)
        }
        compose.onRoot().captureRoboImage("build/capturas/$name.png")
    }

    @Test fun inicioDia() = shot("C_inicio_dia", model())
    @Test fun inicioNoche() = shot("C_inicio_noche", model(night = true))
    @Test fun musicaDia() = shot("C_musica_dia", music(false))
    @Test fun musicaNoche() = shot("C_musica_noche", music(true))
    @Test fun juegoNoche() = shot("C_juego_noche", gaming(true))
    @Test fun escuchandoDia() = shot("C_escuchando_dia", model().copy(state = AssistantState.LISTENING, pulse = 2))
    @Test fun pensandoNoche() = shot("C_pensando_noche", model(night = true).copy(state = AssistantState.THINKING))
    @Test fun avisosDia() = shot("C_avisos_dia", model(base.copy(pcNotes = notes, freshNotes = setOf(1L), notesKnown = true)))
    @Test fun confirmarDia() = shot("C_confirmar_dia", model(base.copy(pending = PendingConfirm("apagar", "n1", "Voy a apagar el PC.", 15))))
    @Test fun reconectandoNoche() = shot(
        "C_reconectando_noche", model(base.copy(link = LinkStatus.RECONNECTING, retryInMs = 4_000, telemetry = null), night = true),
    )
    @Test fun ajustesDia() = shot("C_ajustes_dia", model(), tap = "dock-mas")
    @Test fun ajustesNoche() = shot("C_ajustes_noche", model(night = true), tap = "dock-mas")
}
