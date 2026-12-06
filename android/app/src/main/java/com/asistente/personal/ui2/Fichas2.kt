package com.asistente.personal.ui2

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.asistente.personal.ui.LayoutArgs
import com.asistente.personal.ui.Text

/*
 * Las fichas del inicio (diseño «Vega viva»): hasta cuatro cosas que eliges tú en «Más» (Moodle, gastos, estudio, gimnasio, el PC).
 * Cada una dice lo suyo de un vistazo y, al tocarla, abre su pantalla. Ocupan el hueco del PC mientras el PC va tranquilo; si hay
 * un juego o algo se calienta, ese hueco vuelve a ser el de las barras del PC.
 */

internal enum class Ficha(val key: String, val label: String) {
    MOODLE("moodle", "Moodle"), GASTOS("gastos", "Gastos"), ESTUDIO("estudio", "Estudio"), GYM("gym", "Gimnasio"), PC("pc", "El PC");

    companion object {
        fun of(key: String): Ficha? = entries.firstOrNull { it.key == key }
    }
}

/** Las fichas que se ven: como mucho 4, al menos 1. */
internal const val MAX_FICHAS = 4
internal val DEFAULT_FICHAS = listOf(Ficha.PC, Ficha.MOODLE, Ficha.GASTOS, Ficha.ESTUDIO)

/**
 * Pone o quita una ficha. No se queda nunca sin ninguna; si ya hay 4 y se elige otra, sale la que lleva más tiempo puesta.
 */
internal fun toggleFicha(current: List<Ficha>, f: Ficha): List<Ficha> = when {
    f in current -> if (current.size > 1) current - f else current
    current.size < MAX_FICHAS -> current + f
    else -> current.drop(1) + f
}

/** Las fichas elegidas (se guardan en el teléfono). */
internal object HomeTiles {
    private var prefs: android.content.SharedPreferences? = null
    private var state by mutableStateOf(DEFAULT_FICHAS)
    val list: List<Ficha> get() = state

    fun toggle(f: Ficha) {
        state = toggleFicha(state, f)
        prefs?.edit()?.putString(KEY, state.joinToString(",") { it.key })?.apply()
    }

    fun load(p: android.content.SharedPreferences) {
        prefs = p
        state = p.getString(KEY, null)?.split(',')?.mapNotNull { Ficha.of(it) }?.distinct()?.take(MAX_FICHAS)?.ifEmpty { null } ?: DEFAULT_FICHAS
    }

    private const val KEY = "fichas_inicio"
}

private class FichaLook(val name: String, val icon: String, val accent: Color, val value: String, val alert: Boolean, val onOpen: () -> Unit)

/** Cada ficha con su forma (como en el diseño: no todas iguales). */
private fun shapeOf(f: Ficha) = when (f) {
    Ficha.MOODLE -> RoundedCornerShape(22.dp, 22.dp, 22.dp, 8.dp)
    Ficha.GASTOS -> RoundedCornerShape(22.dp)
    Ficha.ESTUDIO -> RoundedCornerShape(28.dp)
    Ficha.GYM -> RoundedCornerShape(22.dp, 8.dp, 22.dp, 22.dp)
    Ficha.PC -> RoundedCornerShape(16.dp)
}

@Composable
private fun lookOf(f: Ficha, x: LayoutArgs, p: Pal): FichaLook {
    val m = x.m
    val ui = m.ui
    return when (f) {
        Ficha.MOODLE -> {
            val now = m.wallMs / 1000
            val items = ui.tasks
            val next = items.orEmpty().filter { it.due > now }.minByOrNull { it.due }
            val overdue = items.orEmpty().count { it.due <= now }
            val value = when {
                items == null -> "—"
                // En la ficha solo cabe lo corto: «en 3 h», «mañana», «lun 7» (la hora se ve al abrir el tablero).
                next != null -> dueLabel(next.due, now).substringBefore(" · ").let { if (it.startsWith("mañana")) "mañana" else it }
                else -> "al día"
            }
            FichaLook(f.label, "cap", p.sun, value, overdue > 0, x.onTablero)
        }
        Ficha.GASTOS -> {
            val e = ui.expenses
            FichaLook(f.label, "wallet", p.mint, e?.let { rd(it.total) } ?: "—", (e?.pending?.size ?: 0) > 0, x.onExpenses)
        }
        Ficha.ESTUDIO -> {
            val s = ui.study
            val now = rememberStudyClock(m, s)
            val value = when {
                s == null -> "—"
                s.phase == "idle" -> "hoy " + minutesLabel(s.todayMin)
                else -> mmss(studyLeft(s, ui.studyAt, now))
            }
            FichaLook(f.label, "book", p.lilac, value, false, x.onStudy)
        }
        Ficha.GYM -> {
            val s = ui.streak
            val value = when {
                s == null -> "—"
                else -> "${s.count} día${if (s.count == 1) "" else "s"}" + if (s.today) " ✓" else ""
            }
            FichaLook(f.label, "flame", p.coral, value, false, x.onRacha)
        }
        Ficha.PC -> {
            val t = ui.telemetry
            val value = t?.let { "${it.cpu} %" + (it.gpuTemp?.let { g -> " · $g°" } ?: "") } ?: "—"
            FichaLook(f.label, "chip", p.sky, value, false, x.onMesa)
        }
    }
}

/** El hueco de arriba a la derecha con las fichas elegidas: de dos en dos por fila. */
@Composable
internal fun FichasTile(x: LayoutArgs, p: Pal, modifier: Modifier) {
    val list = HomeTiles.list
    Column(modifier.testTag("fichas"), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        list.chunked(2).forEach { row ->
            Row(Modifier.weight(1f).fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.forEach { f -> FichaCell(f, lookOf(f, x, p), p, Modifier.weight(1f).fillMaxHeight()) }
            }
        }
    }
}

@Composable
private fun FichaCell(f: Ficha, l: FichaLook, p: Pal, modifier: Modifier) {
    val iconColor = if (l.accent.luminance() > 0.6f && !p.night) p.ink else l.accent
    Box(
        modifier.clip(shapeOf(f)).background(p.tile).clickable(onClick = l.onOpen)
            .semantics { contentDescription = "${l.name}: ${l.value}" }.testTag("ficha-${f.key}"),
    ) {
        Column(Modifier.padding(start = 12.dp, end = 10.dp, top = 8.dp, bottom = 8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(22.dp).background(l.accent.copy(alpha = if (p.night) 0.22f else 0.2f), CircleShape), contentAlignment = Alignment.Center) {
                    Icon2(l.icon, iconColor, 13.dp)
                }
                Spacer(Modifier.width(7.dp))
                Text(l.name, maxLines = 1, style = Type2.body(12.sp, p.ink2))
            }
            Spacer(Modifier.weight(1f))
            Text(l.value, maxLines = 1, style = Type2.body(17.sp, p.ink, FontWeight.SemiBold))
        }
        if (l.alert) Box(Modifier.align(Alignment.TopEnd).padding(top = 9.dp, end = 10.dp).size(8.dp).background(p.coral, CircleShape))
    }
}

/** En «Más»: las fichas para elegir (resaltadas las que se ven). */
@Composable
internal fun FichasPicker(p: Pal, modifier: Modifier = Modifier) {
    val chosen = HomeTiles.list
    Column(modifier, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Ficha.entries.chunked(3).forEach { row ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                row.forEach { f ->
                    val on = f in chosen
                    Text(
                        f.label, maxLines = 1, style = Type2.body(12.sp, if (on) p.tile else p.ink2, if (on) FontWeight.SemiBold else FontWeight.Medium).copy(textAlign = androidx.compose.ui.text.style.TextAlign.Center),
                        modifier = Modifier.weight(1f).height(32.dp).clip(RoundedCornerShape(16.dp)).background(if (on) p.ink else p.tile2)
                            .clickable { HomeTiles.toggle(f) }.padding(top = 8.dp).testTag("elegir-${f.key}"),
                    )
                }
                repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}
