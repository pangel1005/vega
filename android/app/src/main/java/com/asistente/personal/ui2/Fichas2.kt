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
 * Van en fila bajo «Ahora»: cada una dice lo suyo de un vistazo (nombre, valor y una línea), con una raya de su color abajo, y al
 * tocarla abre su pantalla. El PC ya va en la pastilla de arriba, así que de entrada no sale como ficha (se puede poner).
 */

internal enum class Ficha(val key: String, val label: String) {
    MOODLE("moodle", "Moodle"), GASTOS("gastos", "Gastos"), ESTUDIO("estudio", "Estudio"), GYM("gym", "Gimnasio"), PC("pc", "El PC");

    companion object {
        fun of(key: String): Ficha? = entries.firstOrNull { it.key == key }
    }
}

/** Las fichas que se ven: como mucho 4, al menos 1. */
internal const val MAX_FICHAS = 4
internal val DEFAULT_FICHAS = listOf(Ficha.MOODLE, Ficha.GASTOS, Ficha.ESTUDIO, Ficha.GYM)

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

internal class FichaLook(
    val name: String, val icon: String, val accent: Color, val value: String, val sub: String, val alert: Boolean,
    /** Cuánto se llena la raya de color de abajo (0–1). */
    val meter: Float, val onOpen: () -> Unit,
)

/** Cada ficha con su forma (como en el diseño: no todas iguales). */
private fun shapeOf(f: Ficha) = when (f) {
    Ficha.MOODLE -> RoundedCornerShape(22.dp, 22.dp, 22.dp, 8.dp)
    Ficha.GASTOS -> RoundedCornerShape(22.dp)
    Ficha.ESTUDIO -> RoundedCornerShape(30.dp)
    Ficha.GYM -> RoundedCornerShape(22.dp, 8.dp, 22.dp, 22.dp)
    Ficha.PC -> RoundedCornerShape(18.dp)
}

@Composable
internal fun lookOf(f: Ficha, x: LayoutArgs, p: Pal): FichaLook {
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
            val sub = when {
                overdue > 0 -> "$overdue vencida${if (overdue == 1) "" else "s"}"
                next != null -> next.title
                else -> "sin entregas"
            }
            // La raya se llena según se acerca la entrega (vacía a una semana, llena al cerrar).
            val meter = next?.let { 1f - ((it.due - now) / (7 * 86_400f)).coerceIn(0f, 1f) } ?: 0f
            FichaLook(f.label, "cap", p.sky, value, sub, overdue > 0, meter, x.onTablero)
        }
        Ficha.GASTOS -> {
            val e = ui.expenses
            val pending = e?.pending?.size ?: 0
            val sub = when {
                e == null -> ""
                pending > 0 -> "$pending por confirmar"
                else -> "7 días: " + rd(e.week)
            }
            val meter = if (e != null && e.total > 0) (e.week / e.total).toFloat().coerceIn(0f, 1f) else 0f
            FichaLook(f.label, "wallet", p.mint, e?.let { rd(it.total) } ?: "—", sub, pending > 0, meter, x.onExpenses)
        }
        Ficha.ESTUDIO -> {
            val s = ui.study
            val now = rememberStudyClock(m, s)
            val running = s != null && s.phase != "idle"
            val value = when {
                s == null -> "—"
                !running -> minutesLabel(s.todayMin)
                else -> mmss(studyLeft(s, ui.studyAt, now))
            }
            val sub = when {
                s == null -> ""
                running -> s.course.ifEmpty { studyLook(s, p).first }
                else -> "hoy"
            }
            val meter = when {
                s == null -> 0f
                running && s.lengthS > 0 -> 1f - studyLeft(s, ui.studyAt, now) / s.lengthS.toFloat()
                else -> (s.todayMin / (s.focusMin * 4f).coerceAtLeast(1f)).coerceIn(0f, 1f)
            }
            FichaLook(f.label, "book", p.lilac, value, sub, false, meter, x.onStudy)
        }
        Ficha.GYM -> {
            val s = ui.streak
            val value = s?.let { "${it.count} día${if (it.count == 1) "" else "s"}" } ?: "—"
            val sub = when {
                s == null -> ""
                s.today -> "hoy fuiste"
                else -> "hoy toca"
            }
            FichaLook(f.label, "flame", p.coral, value, sub, s != null && !s.today, s?.heat ?: 0f, x.onRacha)
        }
        Ficha.PC -> {
            val t = ui.telemetry
            val calm = pcCalm(t, ui.game != null)
            val numbers = t?.let { "${it.cpu} %" + (it.gpuTemp?.let { g -> " · $g°" } ?: "") } ?: ""
            FichaLook(f.label, "chip", p.mint, if (t == null) "—" else if (calm) "va bien" else "atento", numbers, t != null && !calm, (t?.cpu ?: 0) / 100f, x.onMesa)
        }
    }
}

/** La fila de fichas elegidas (hasta 4), debajo de «Ahora». */
@Composable
internal fun FichasRow(x: LayoutArgs, p: Pal, modifier: Modifier) {
    Row(modifier.testTag("fichas"), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        HomeTiles.list.forEach { f -> FichaCell(f, lookOf(f, x, p), p, Modifier.weight(1f).fillMaxHeight()) }
    }
}

@Composable
private fun FichaCell(f: Ficha, l: FichaLook, p: Pal, modifier: Modifier) {
    // El nombre va en el color de la ficha, oscurecido lo justo para leerse; la raya de abajo, en el color tal cual.
    val nameInk = p.readable(l.accent, 3.5f)
    Box(
        modifier.clip(shapeOf(f)).background(p.tile).clickable(onClick = l.onOpen)
            .semantics { contentDescription = "${l.name}: ${l.value}" }.testTag("ficha-${f.key}"),
    ) {
        Column(Modifier.fillMaxSize().padding(start = 12.dp, end = 8.dp, top = 6.dp, bottom = 8.dp), verticalArrangement = Arrangement.Center) {
            Row(Modifier.height(18.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon2(l.icon, nameInk, 13.dp)
                Spacer(Modifier.width(5.dp))
                Text(l.name, maxLines = 1, style = Type2.body(11.sp, nameInk, FontWeight.Bold))
            }
            Text(l.value, maxLines = 1, style = Type2.body(16.sp, p.ink, FontWeight.Bold, 19.sp))
            if (l.sub.isNotEmpty()) Text(l.sub, maxLines = 1, style = Type2.body(11.sp, if (l.alert) p.readable(p.coral) else p.ink3))
        }
        if (l.meter > 0f) Box(Modifier.align(Alignment.BottomStart).fillMaxWidth(l.meter.coerceIn(0.06f, 1f)).height(4.dp).background(l.accent))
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
