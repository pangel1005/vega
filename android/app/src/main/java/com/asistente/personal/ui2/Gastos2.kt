package com.asistente.personal.ui2

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.asistente.personal.net.ExpenseItem
import com.asistente.personal.net.ExpensesInfo
import com.asistente.personal.net.LinkStatus
import com.asistente.personal.ui.ScreenActions
import com.asistente.personal.ui.ScreenModel
import com.asistente.personal.ui.Text
import java.util.Locale

/*
 * Gastos (en pesos dominicanos): lo lleva el PC. A la izquierda se apunta uno con un teclado de números y la categoría;
 * a la derecha, lo del mes, los consumos que avisó el Banco Popular esperando un toque (✓ apuntar · ✕ no es un gasto),
 * cuánto va por categoría y los últimos (tocar uno deja borrarlo).
 */

private val US = Locale.US

/** 1250.5 → «RD$ 1,250.50»; 300.0 → «RD$ 300». */
internal fun rd(amount: Double): String {
    val cents = Math.round(amount * 100)
    return if (cents % 100 == 0L) "RD$ " + String.format(US, "%,d", cents / 100) else "RD$ " + String.format(US, "%,.2f", amount)
}

/** Lo que queda escrito al pulsar una tecla: cifras (como mucho 7 enteras y 2 decimales), «.» y «<» (borrar). */
internal fun keyIn(typed: String, key: String): String = when (key) {
    "<" -> typed.dropLast(1)
    "." -> if ('.' in typed) typed else if (typed.isEmpty()) "0." else "$typed."
    else -> {
        val dot = typed.indexOf('.')
        when {
            dot >= 0 && typed.length - dot > 2 -> typed
            dot < 0 && typed.length >= 7 -> typed
            typed == "0" -> key
            else -> typed + key
        }
    }
}

/** Lo escrito con comas de miles: «12500.5» → «12,500.5». */
internal fun typedLabel(typed: String): String {
    if (typed.isEmpty()) return "0"
    val whole = typed.substringBefore('.')
    val shown = whole.toLongOrNull()?.let { String.format(US, "%,d", it) } ?: whole
    return if ('.' in typed) shown + "." + typed.substringAfter('.') else shown
}

/** Cada categoría con su color (el mismo en los botones, las barras y los puntos). */
internal fun categoryColor(c: String, p: Pal): Color = when (c) {
    "comida" -> p.coral
    "transporte" -> p.sky
    "universidad" -> p.lilac
    "ocio" -> p.sun
    "compras" -> p.mint
    "salud" -> p.red
    "servicios" -> p.ink2
    else -> p.ink3
}

private val DEFAULT_CATEGORIES = listOf("comida", "transporte", "universidad", "ocio", "compras", "salud", "servicios", "otros")

private fun dayLabel(at: Long): String =
    java.text.SimpleDateFormat("d MMM", Locale("es", "ES")).format(java.util.Date(at * 1000)).trimEnd('.')

@Composable
internal fun ExpensesScreen2(m: ScreenModel, a: ScreenActions, p: Pal, onClose: () -> Unit, modifier: Modifier = Modifier) {
    val e = m.ui.expenses ?: ExpensesInfo()
    val canAct = m.ui.link == LinkStatus.OPEN
    val categories = e.categories.ifEmpty { DEFAULT_CATEGORIES }
    var typed by remember { mutableStateOf("") }
    var category by remember { mutableStateOf(categories.first()) }
    var armed by remember { mutableStateOf<Int?>(null) } // el último que se tocó: enseña «Borrar»
    val amount = typed.toDoubleOrNull() ?: 0.0
    val ready = canAct && amount > 0
    Box(modifier.background(p.bg).testTag("expenses-screen")) {
        Row(Modifier.fillMaxSize().padding(18.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            // ── Izquierda: apuntar uno ──
            Column(
                Modifier.weight(1.2f).fillMaxHeight().clip(RoundedCornerShape(30.dp)).background(p.tile).padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("APUNTAR UN GASTO", maxLines = 1, style = Type2.label(p.ink3))
                        Text(
                            "RD$ " + typedLabel(typed), maxLines = 1,
                            style = Type2.num(34.sp, if (typed.isEmpty()) p.ink3 else p.ink), modifier = Modifier.testTag("expense-typed"),
                        )
                    }
                    val accent = categoryColor(category, p)
                    Box(
                        Modifier.height(50.dp).clip(RoundedCornerShape(50)).background(if (ready) accent else p.tile2)
                            .clickable(enabled = ready) {
                                a.expenses("add", amount, category, null)
                                typed = ""
                            }
                            .padding(horizontal = 20.dp).testTag("expense-add"),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            if (canAct) "Apuntar" else "Sin PC", maxLines = 1,
                            style = Type2.body(16.sp, if (ready) onAccent(accent) else p.ink3, FontWeight.Bold),
                        )
                    }
                }
                Row(Modifier.weight(1f).fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    // El teclado de números.
                    Column(Modifier.weight(0.8f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf(listOf("1", "2", "3"), listOf("4", "5", "6"), listOf("7", "8", "9"), listOf(".", "0", "<")).forEach { row ->
                            Row(Modifier.weight(1f).fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                row.forEach { k ->
                                    Box(
                                        Modifier.weight(1f).fillMaxHeight().clip(RoundedCornerShape(14.dp)).background(p.tile2)
                                            .clickable { typed = keyIn(typed, k) }.testTag("key-$k"),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        if (k == "<") Icon2("backspace", p.ink, 22.dp) else Text(k, maxLines = 1, style = Type2.num(22.sp, p.ink))
                                    }
                                }
                            }
                        }
                    }
                    // La categoría.
                    Column(Modifier.weight(1.3f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        categories.chunked(2).forEach { row ->
                            Row(Modifier.weight(1f).fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                row.forEach { c ->
                                    val on = c == category
                                    val color = categoryColor(c, p)
                                    Row(
                                        Modifier.weight(1f).fillMaxHeight().clip(RoundedCornerShape(14.dp)).background(if (on) color else p.tile2)
                                            .clickable { category = c }.padding(horizontal = 7.dp).testTag("cat-$c"),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        if (!on) {
                                            Box(Modifier.size(8.dp).clip(RoundedCornerShape(50)).background(color))
                                            Spacer(Modifier.width(6.dp))
                                        }
                                        Text(
                                            c.replaceFirstChar { it.uppercase() }, maxLines = 1,
                                            style = Type2.body(13.sp, if (on) onAccent(color) else p.ink, if (on) FontWeight.Bold else FontWeight.Medium),
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
            // ── Derecha: el mes ──
            Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("Gastos", maxLines = 1, style = Type2.body(20.sp, p.ink, FontWeight.Bold))
                    val n = e.pending.size
                    VegaSays(
                        Outfit.COIN, p.mint, if (n > 0) "$n por confirmar" else "Dime y lo apunto", p,
                        Modifier.weight(1f).padding(start = 10.dp, end = 8.dp),
                    )
                    RoundBtn("cancel", 34.dp, p.tile2, p.ink, onClose, Modifier.testTag("expenses-close"))
                }
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    MoneyStat(e.label.substringBefore(' ').uppercase().ifEmpty { "MES" }, rd(e.total), p, Modifier.weight(1.2f), "expenses-total")
                    MoneyStat("7 DÍAS", rd(e.week), p, Modifier.weight(1f))
                }
                Column(
                    Modifier.weight(1f).fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(p.tile).padding(12.dp)
                        .verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(7.dp),
                ) {
                    if (e.pending.isNotEmpty()) {
                        Text("DEL BANCO · ¿LOS APUNTO?", maxLines = 1, style = Type2.label(p.readable(p.coral)))
                        e.pending.forEach { item -> PendingRow(item, p, canAct, a) }
                        Spacer(Modifier.height(2.dp))
                    }
                    Text("ESTE MES POR CATEGORÍA", maxLines = 1, style = Type2.label(p.ink3))
                    if (e.byCategory.isEmpty()) Text("Aún nada este mes.", style = Type2.body(13.sp, p.ink2))
                    val top = e.byCategory.maxOfOrNull { it.second }?.takeIf { it > 0 } ?: 1.0
                    e.byCategory.forEach { (c, v) ->
                        Column {
                            Row {
                                Text(c.replaceFirstChar { it.uppercase() }, maxLines = 1, style = Type2.body(13.sp, p.ink), modifier = Modifier.weight(1f))
                                Text(rd(v), maxLines = 1, style = Type2.body(13.sp, p.ink2))
                            }
                            Box(Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(50)).background(p.tile2)) {
                                Box(Modifier.fillMaxWidth((v / top).toFloat()).fillMaxHeight().clip(RoundedCornerShape(50)).background(categoryColor(c, p)))
                            }
                        }
                    }
                    if (e.recent.isNotEmpty()) {
                        Spacer(Modifier.height(2.dp))
                        Text("ÚLTIMOS", maxLines = 1, style = Type2.label(p.ink3))
                    }
                    e.recent.forEach { item ->
                        Row(
                            Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                                .clickable { armed = if (armed == item.id) null else item.id }.padding(vertical = 3.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Box(Modifier.size(8.dp).clip(RoundedCornerShape(50)).background(categoryColor(item.category, p)))
                            Spacer(Modifier.width(8.dp))
                            Text(
                                item.note.ifEmpty { item.category.replaceFirstChar { it.uppercase() } } + " · " + dayLabel(item.at),
                                maxLines = 1, style = Type2.body(13.sp, p.ink), modifier = Modifier.weight(1f),
                            )
                            if (armed == item.id && canAct) {
                                Box(
                                    Modifier.clip(RoundedCornerShape(50)).background(p.red)
                                        .clickable { a.expenses("delete", 0.0, item.category, item.id); armed = null }
                                        .padding(horizontal = 12.dp, vertical = 5.dp).testTag("delete-${item.id}"),
                                ) { Text("Borrar", maxLines = 1, style = Type2.body(12.sp, Color.White, FontWeight.Bold)) }
                            } else {
                                Text(rd(item.amount), maxLines = 1, style = Type2.body(13.sp, p.ink2, FontWeight.SemiBold))
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun PendingRow(item: ExpenseItem, p: Pal, canAct: Boolean, a: ScreenActions) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(p.tile2).padding(start = 12.dp, end = 4.dp, top = 4.dp, bottom = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(rd(item.amount), maxLines = 1, style = Type2.body(15.sp, p.ink, FontWeight.Bold))
            Text(
                listOf(item.note.ifEmpty { "Banco Popular" }, item.category.replaceFirstChar { it.uppercase() }).joinToString(" · "),
                maxLines = 1, style = Type2.body(12.sp, p.ink2),
            )
        }
        if (canAct) {
            RoundBtn("cancel", 34.dp, p.tile, p.ink, { a.expenses("delete", 0.0, item.category, item.id) }, Modifier.testTag("pending-no-${item.id}"))
            RoundBtn("check", 34.dp, p.mint, onAccent(p.mint), { a.expenses("confirm", 0.0, item.category, item.id) }, Modifier.testTag("pending-ok-${item.id}"))
        }
    }
}

@Composable
private fun MoneyStat(label: String, value: String, p: Pal, modifier: Modifier, tag: String = "") {
    Column(modifier.clip(RoundedCornerShape(20.dp)).background(p.tile).padding(horizontal = 14.dp, vertical = 9.dp)) {
        Text(label, maxLines = 1, style = Type2.label(p.ink3))
        Text(value, maxLines = 1, style = Type2.num(22.sp, p.ink), modifier = if (tag.isEmpty()) Modifier else Modifier.testTag(tag))
    }
}

/** La página «Gastos» del mosaico «Ahora»: lo del mes y, si el banco avisó de algo, cuántos esperan un toque. */
@Composable
internal fun NowExpenses(m: ScreenModel, p: Pal, onOpen: () -> Unit) {
    val e = m.ui.expenses ?: ExpensesInfo()
    Row(
        Modifier.fillMaxSize().clickable(onClick = onOpen).padding(start = 18.dp, end = 14.dp, top = 12.dp, bottom = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text("GASTOS · ${e.label.substringBefore(' ').uppercase()}", maxLines = 1, style = Type2.label(p.readable(p.sky)))
            Spacer(Modifier.height(4.dp))
            Text(rd(e.total), maxLines = 1, style = Type2.num(40.sp, p.ink), modifier = Modifier.testTag("now-expenses-total"))
            val n = e.pending.size
            if (n > 0) {
                Text("$n del banco por confirmar", maxLines = 1, style = Type2.body(13.sp, p.readable(p.coral), FontWeight.SemiBold))
            } else {
                Text("Últimos 7 días: ${rd(e.week)}", maxLines = 1, style = Type2.body(13.sp, p.ink2))
            }
        }
        Icon2("wallet", p.ink2, 40.dp)
    }
}
