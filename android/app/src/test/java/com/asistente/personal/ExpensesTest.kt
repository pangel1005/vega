package com.asistente.personal

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.click
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import com.asistente.personal.net.AssistantState
import com.asistente.personal.net.ExpenseItem
import com.asistente.personal.net.ExpensesInfo
import com.asistente.personal.net.LinkStatus
import com.asistente.personal.net.Protocol
import com.asistente.personal.net.ServerEvent
import com.asistente.personal.state.UiState
import com.asistente.personal.state.reduce
import com.asistente.personal.state.Action
import com.asistente.personal.ui.ScreenActions
import com.asistente.personal.ui.ScreenModel
import com.asistente.personal.ui2.DayPal
import com.asistente.personal.ui2.ExpensesScreen2
import com.asistente.personal.ui2.NightPal
import com.asistente.personal.ui2.Pal
import com.asistente.personal.ui2.ThemeMode
import com.asistente.personal.ui2.keyIn
import com.asistente.personal.ui2.rd
import com.asistente.personal.ui2.typedLabel
import com.github.takahirom.roborazzi.captureRoboImage
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** Los gastos: lo que llega del PC, el teclado, la pantalla y lo que manda (apuntar, confirmar lo del banco, borrar). */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [35], qualifiers = "w800dp-h360dp-land-xhdpi")
class ExpensesTest {
    @get:Rule val compose = createComposeRule()

    private val cats = listOf("comida", "transporte", "universidad", "ocio", "compras", "salud", "servicios", "otros")
    private val month = ExpensesInfo(
        label = "diciembre 2026", total = 4_350.5, week = 1_200.0, categories = cats,
        byCategory = listOf("comida" to 2_100.0, "transporte" to 1_250.5, "ocio" to 1_000.0),
        pending = listOf(ExpenseItem(9, 1_250.5, "transporte", "Uber *Trip", 1_796_000_000, "banco")),
        recent = listOf(
            ExpenseItem(7, 300.0, "comida", "pizza", 1_795_900_000, "telegram"),
            ExpenseItem(6, 1_000.0, "ocio", "", 1_795_800_000, "telefono"),
        ),
    )

    @Before fun reset() { ThemeMode.mode = 0 }

    private fun model(e: ExpensesInfo?, link: LinkStatus = LinkStatus.OPEN) = ScreenModel(
        ui = UiState(link = link, assistant = "Vega", state = AssistantState.IDLE, expenses = e),
        clock = "16:30", date = "sábado 5 dic", state = AssistantState.IDLE, listening = true, micOn = true,
        battery = 91, charging = false, updateAvailable = false, hasToken = true, pulse = 0, pulseAmount = 0.9f,
        nowMs = 1_000, appVersion = 430000,
    )

    private fun open(m: ScreenModel, a: ScreenActions = ScreenActions(), p: Pal = DayPal) {
        // Sin animaciones infinitas en esta pantalla: el reloj de la prueba puede ir solo.
        compose.setContent { Box(Modifier.fillMaxSize()) { ExpensesScreen2(m, a, p, {}, Modifier.fillMaxSize()) } }
        compose.waitForIdle()
    }

    private fun tap(tag: String) {
        compose.onNodeWithTag(tag).performTouchInput { click() }
        compose.waitForIdle()
    }

    @Test fun moneyAndTheKeypad() {
        assertEquals("RD$ 1,250.50", rd(1250.5)); assertEquals("RD$ 300", rd(300.0)); assertEquals("RD$ 0", rd(0.0))
        var t = ""
        for (k in listOf("0", "1", "2", "5", "0", "0", ".", "5", "0", "9")) t = keyIn(t, k)
        assertEquals("12500.50", t) // el cero de delante se va; como mucho dos decimales
        assertEquals("12,500.50", typedLabel(t)); assertEquals("0", typedLabel(""))
        assertEquals("0.", keyIn("", ".")); assertEquals("12.5", keyIn("12.5", ".")); assertEquals("1", keyIn("12", "<"))
        assertEquals("1234567", keyIn("1234567", "8")) // siete cifras enteras como mucho
    }

    @Test fun theEventIsParsedAndCommandsAreWellFormed() {
        val e = Protocol.parse(
            """{"type":"expenses","label":"diciembre 2026","total":450.5,"week":150,"by_category":[{"category":"comida","amount":300}],
            "pending":[{"id":3,"amount":1000,"category":"comida","note":"Pizza Hut","at":1796000000,"source":"banco"}],
            "recent":[],"categories":["comida","otros"]}""",
        ) as ServerEvent.Expenses
        assertEquals(450.5, e.expenses.total, 0.0); assertEquals(listOf("comida" to 300.0), e.expenses.byCategory)
        assertEquals(ExpenseItem(3, 1000.0, "comida", "Pizza Hut", 1_796_000_000, "banco"), e.expenses.pending[0])
        assertEquals(e.expenses, reduce(UiState(), Action.Server(e)).expenses)
        val add = JSONObject(Protocol.expenses("add", 300.0, "ocio"))
        assertEquals("expenses", add.getString("type")); assertEquals(300.0, add.getDouble("amount"), 0.0)
        assertEquals("ocio", add.getString("category")); assertFalse(add.has("id"))
        assertEquals(9, JSONObject(Protocol.expenses("confirm", id = 9)).getInt("id"))
    }

    @Test fun typingAnAmountAndACategoryAddsIt() {
        val sent = mutableListOf<List<Any?>>()
        open(model(month), ScreenActions(expenses = { a, v, c, id -> sent += listOf(a, v, c, id) }))
        compose.onRoot().captureRoboImage("build/capturas/gastos_dia.png")
        tap("expense-add") // sin importe no hace nada
        listOf("3", "5", "0").forEach { tap("key-$it") }
        tap("cat-ocio")
        compose.onNodeWithTag("expense-typed").assertTextEquals("RD$ 350")
        tap("expense-add")
        assertEquals(listOf(listOf<Any?>("add", 350.0, "ocio", null)), sent)
        compose.onNodeWithTag("expense-typed").assertTextEquals("RD$ 0") // listo para el siguiente
    }

    @Test fun bankOnesAreConfirmedOrDiscardedAndRecentOnesCanBeDeleted() {
        val sent = mutableListOf<List<Any?>>()
        open(model(month), ScreenActions(expenses = { a, v, c, id -> sent += listOf(a, v, c, id) }))
        compose.onNodeWithText("Uber *Trip · Transporte").assertIsDisplayed()
        tap("pending-ok-9")
        tap("pending-no-9")
        compose.onNodeWithText("pizza · ", substring = true).performScrollTo().performTouchInput { click() }
        compose.waitForIdle()
        tap("delete-7")
        assertEquals(listOf("confirm", "delete", "delete"), sent.map { it[0] })
        assertEquals(listOf(9, 9, 7), sent.map { it[3] })
        compose.onNodeWithTag("expenses-total").assertTextEquals("RD$ 4,350.50")
    }

    @Test fun atNightAndWithoutThePc() {
        open(model(month.copy(pending = emptyList()), LinkStatus.RECONNECTING), p = NightPal)
        compose.onNodeWithText("Sin PC").assertIsDisplayed()
        compose.onRoot().captureRoboImage("build/capturas/gastos_noche_sin_pc.png")
    }

    @Test fun anEmptyMonth() {
        open(model(null))
        compose.onNodeWithText("Aún nada este mes.").assertIsDisplayed()
        compose.onNodeWithTag("expenses-total").assertTextEquals("RD$ 0")
    }
}
