package com.asistente.personal

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.click
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performTouchInput
import com.asistente.personal.net.AssistantState
import com.asistente.personal.net.LinkStatus
import com.asistente.personal.net.Protocol
import com.asistente.personal.net.ServerEvent
import com.asistente.personal.net.StudyInfo
import com.asistente.personal.state.Action
import com.asistente.personal.state.UiState
import com.asistente.personal.state.reduce
import com.asistente.personal.ui.ScreenActions
import com.asistente.personal.ui.ScreenModel
import com.asistente.personal.ui2.DayPal
import com.asistente.personal.ui2.NightPal
import com.asistente.personal.ui2.Pal
import com.asistente.personal.ui2.StudyScreen2
import com.asistente.personal.ui2.ThemeMode
import com.asistente.personal.ui2.mmss
import com.asistente.personal.ui2.studyLeft
import com.github.takahirom.roborazzi.captureRoboImage
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** El modo estudio: la cuenta atrás que sigue el teléfono, la pantalla y lo que manda al PC. */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [35], qualifiers = "w800dp-h360dp-land-xhdpi")
class StudyTest {
    @get:Rule val compose = createComposeRule()

    private val courses = listOf("Cálculo I", "Redes", "Mantenimiento de Software", "Administración")
    private val idle = StudyInfo(
        todayMin = 50, weekMin = 245, streak = 3, streakToday = true, courses = courses,
        byCourse = listOf("Cálculo I" to 125, "Redes" to 75, "Administración" to 45),
    )
    private val focus = idle.copy(phase = "focus", course = "Cálculo I", leftS = 1122, lengthS = 1500, round = 2)

    @Before fun reset() { ThemeMode.mode = 0 }

    private fun model(s: StudyInfo?, link: LinkStatus = LinkStatus.OPEN) = ScreenModel(
        ui = UiState(link = link, assistant = "Vega", state = AssistantState.IDLE, study = s, studyAt = 1_000),
        clock = "16:30", date = "sábado 5 dic", state = AssistantState.IDLE, listening = true, micOn = true,
        battery = 91, charging = false, updateAvailable = false, hasToken = true, pulse = 0, pulseAmount = 0.9f,
        nowMs = 1_000, appVersion = 430000,
    ).copy(clockMs = { 1_000 })

    private fun open(m: ScreenModel, a: ScreenActions = ScreenActions(), p: Pal = DayPal) {
        compose.mainClock.autoAdvance = false
        compose.setContent { Box(Modifier.fillMaxSize()) { StudyScreen2(m, a, p, {}, Modifier.fillMaxSize()) } }
        compose.mainClock.advanceTimeBy(800)
    }

    @Test fun theCountdownFollowsTheClockAndStopsWhenPaused() {
        assertEquals(1122, studyLeft(focus, 1_000, 1_000))
        assertEquals(1112, studyLeft(focus, 1_000, 11_000))
        assertEquals(0, studyLeft(focus, 1_000, 10_000_000))
        assertEquals(500, studyLeft(focus.copy(phase = "paused", leftS = 500), 1_000, 99_000))
        assertEquals(0, studyLeft(idle, 1_000, 99_000))
        assertEquals("18:42", mmss(1122)); assertEquals("0:05", mmss(5))
    }

    @Test fun theEventIsParsedAndCommandsAreWellFormed() {
        val e = Protocol.parse(
            """{"type":"study","phase":"focus","course":"Redes","left_s":300,"length_s":1500,"round":1,"focus_min":25,
            "break_min":5,"today_min":25,"week_min":90,"by_course":[{"course":"Redes","minutes":90}],"streak":2,
            "streak_today":true,"courses":["Redes","Cálculo I"]}""",
        ) as ServerEvent.Study
        assertEquals("focus", e.study.phase); assertEquals(300, e.study.leftS)
        assertEquals(listOf("Redes" to 90), e.study.byCourse); assertEquals(listOf("Redes", "Cálculo I"), e.study.courses)
        val s = reduce(UiState(), Action.Study(e.study, 42))
        assertEquals(e.study, s.study); assertEquals(42L, s.studyAt)
        val m = JSONObject(Protocol.study("start", "Redes", 50, 10))
        assertEquals("study", m.getString("type")); assertEquals("start", m.getString("action"))
        assertEquals("Redes", m.getString("course")); assertEquals(50, m.getInt("focus_min")); assertEquals(10, m.getInt("break_min"))
    }

    @Test fun choosingACourseAndRhythmStartsIt() {
        val sent = mutableListOf<List<Any>>()
        open(model(idle), ScreenActions(study = { a, c, f, b -> sent += listOf(a, c, f, b) }))
        compose.onRoot().captureRoboImage("build/capturas/estudio_elegir_dia.png")
        compose.onAllNodesWithText("Redes")[0].performTouchInput { click() } // el botón (también sale en la lista por materia)
        compose.onNodeWithText("50 · 10").performTouchInput { click() }
        compose.waitForIdle()
        compose.onNodeWithTag("study-start").performTouchInput { click() }
        compose.waitForIdle()
        assertEquals(listOf(listOf<Any>("start", "Redes", 50, 10)), sent)
    }

    @Test fun focusShowsTheCountdownAndControls() {
        val sent = mutableListOf<String>()
        open(model(focus), ScreenActions(study = { a, _, _, _ -> sent += a }))
        compose.onNodeWithTag("study-left").assertTextEquals("18:42")
        compose.onRoot().captureRoboImage("build/capturas/estudio_enfoque_dia.png")
        compose.onNodeWithTag("study-pause").performTouchInput { click() }
        compose.waitForIdle()
        compose.onNodeWithTag("study-stop").performTouchInput { click() }
        compose.waitForIdle()
        assertEquals(listOf("pause", "stop"), sent)
    }

    @Test fun breakAtNight() {
        open(model(focus.copy(phase = "break", leftS = 240, lengthS = 300)), p = NightPal)
        compose.onNodeWithText("DESCANSO · Cálculo I").assertIsDisplayed()
        compose.onRoot().captureRoboImage("build/capturas/estudio_descanso_noche.png")
    }

    @Test fun withoutThePcItCannotStart() {
        open(model(idle, LinkStatus.RECONNECTING))
        compose.onNodeWithText("Sin conexión con el PC").assertIsDisplayed()
    }
}
