package com.asistente.personal

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.unit.dp
import com.asistente.personal.net.AssistantState
import com.asistente.personal.net.LinkStatus
import com.asistente.personal.state.Action
import com.asistente.personal.state.UiState
import com.asistente.personal.state.reduce
import com.asistente.personal.ui.BatteryHeat
import com.asistente.personal.ui.ScreenActions
import com.asistente.personal.ui.ScreenModel
import com.asistente.personal.ui.VegaScreen
import com.asistente.personal.ui.batteryHeat
import com.asistente.personal.ui2.LocalRailInset
import com.github.takahirom.roborazzi.captureRoboImage
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** La batería del teléfono, que vive enchufado al PC: templada desde 40 °C, caliente desde 45 °C, con margen para volver. */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [35], qualifiers = "w800dp-h360dp-land-xhdpi")
class BatteryHeatTest {
    @get:Rule val compose = createComposeRule()

    @Test fun normalTemperaturesAreFine() {
        assertEquals(BatteryHeat.OK, batteryHeat(33, false, BatteryHeat.OK))
        assertEquals(BatteryHeat.OK, batteryHeat(null, false, BatteryHeat.WARM)) // sin lectura no se inventa nada
    }

    @Test fun fortyIsWarmAndFortyFiveIsHot() {
        assertEquals(BatteryHeat.WARM, batteryHeat(40, false, BatteryHeat.OK))
        assertEquals(BatteryHeat.HOT, batteryHeat(45, false, BatteryHeat.WARM))
    }

    @Test fun itCoolsDownWithAMargin() {
        assertEquals(BatteryHeat.HOT, batteryHeat(44, false, BatteryHeat.HOT)) // no baja por un grado
        assertEquals(BatteryHeat.WARM, batteryHeat(42, false, BatteryHeat.HOT))
        assertEquals(BatteryHeat.WARM, batteryHeat(39, false, BatteryHeat.WARM))
        assertEquals(BatteryHeat.OK, batteryHeat(37, false, BatteryHeat.WARM))
        assertEquals(BatteryHeat.OK, batteryHeat(39, false, BatteryHeat.OK)) // subiendo, 39 aún va bien
    }

    @Test fun androidSayingOverheatIsHotWhateverTheNumber() =
        assertEquals(BatteryHeat.HOT, batteryHeat(30, true, BatteryHeat.OK))

    @Test fun thePhoneNoticeShowsWhatVegaSays() {
        val s = reduce(UiState(), Action.LocalNotice("El teléfono está caliente (46 °C). Bajo el brillo hasta que se enfríe.", ok = true))
        assertEquals("El teléfono está caliente (46 °C). Bajo el brillo hasta que se enfríe.", s.notice?.text)
        assertEquals(true, s.notice?.ok) // un aviso, no un error: la cara no se pone de «algo falló»
    }

    private fun open(temp: Int?, heat: BatteryHeat, notice: String? = null) {
        var ui = UiState(link = LinkStatus.OPEN, assistant = "Vega", state = AssistantState.IDLE)
        if (notice != null) ui = reduce(ui, Action.LocalNotice(notice, ok = true))
        val model = ScreenModel(
            ui = ui, clock = "14:05", date = "miércoles 4 nov", state = AssistantState.IDLE, listening = true, micOn = true,
            battery = 100, charging = true, updateAvailable = false, hasToken = true, pulse = 0, pulseAmount = 0.9f,
            nowMs = 1_000, appVersion = 430000, batteryTemp = temp, batteryHeat = heat,
        ).copy(clockMs = { 1_000 })
        compose.mainClock.autoAdvance = false
        compose.setContent { CompositionLocalProvider(LocalRailInset provides 47.dp) { VegaScreen(model, ScreenActions()) } }
        compose.mainClock.advanceTimeBy(1_500)
    }

    @Test fun theRailSaysTheTemperatureWhenItIsHot() {
        open(46, BatteryHeat.HOT)
        compose.onNodeWithContentDescription("Batería del teléfono 100 %, cargando, 46 grados, caliente").assertIsDisplayed()
        compose.onNodeWithText("46°").assertIsDisplayed()
    }

    @Test fun whenAllIsWellTheRailShowsThePercentage() {
        open(33, BatteryHeat.OK)
        compose.onNodeWithContentDescription("Batería del teléfono 100 %, cargando, 33 grados").assertIsDisplayed()
        compose.onNodeWithText("100").assertIsDisplayed()
    }

    @Test fun shotHot() {
        open(46, BatteryHeat.HOT, "El teléfono está caliente (46 °C). Bajo el brillo hasta que se enfríe.")
        compose.onRoot().captureRoboImage("build/capturas/D_bateria_caliente.png")
    }
}
