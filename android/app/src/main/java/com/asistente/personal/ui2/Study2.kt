package com.asistente.personal.ui2

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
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
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.asistente.personal.net.LinkStatus
import com.asistente.personal.net.StudyInfo
import com.asistente.personal.ui.ScreenActions
import com.asistente.personal.ui.ScreenModel
import com.asistente.personal.ui.Text
import kotlinx.coroutines.delay

/*
 * El modo estudio: un Pomodoro grande que lleva el PC (la voz, el teléfono y el resumen ven el mismo reloj).
 * Antes de empezar se elige la materia (las de Moodle) y el ritmo (25/5 o 50/10). Mientras se estudia: un aro que se
 * vacía, la cuenta atrás y tres botones (pausa, saltar, terminar). A la derecha, lo estudiado hoy, en la semana, por
 * materia y la llama de estudio.
 */

/** Segundos que quedan de la fase, siguiendo la cuenta atrás desde que llegó el estado del PC. */
internal fun studyLeft(s: StudyInfo, receivedAt: Long, now: Long): Int = when (s.phase) {
    "focus", "break" -> (s.leftS - ((now - receivedAt) / 1000).toInt()).coerceAtLeast(0)
    "paused" -> s.leftS
    else -> 0
}

internal fun mmss(seconds: Int): String = "%d:%02d".format(seconds / 60, seconds % 60)

internal fun minutesLabel(n: Int): String = if (n < 60) "$n min" else "${n / 60} h" + if (n % 60 > 0) " ${n % 60} min" else ""

/** La fase en palabras y su color: enfoque en coral, descanso en menta, pausa en gris. */
internal fun studyLook(s: StudyInfo, p: Pal): Pair<String, Color> = when (s.phase) {
    "focus" -> "ENFOQUE" to p.coral
    "break" -> "DESCANSO" to p.mint
    "paused" -> "EN PAUSA" to p.ink3
    else -> "LISTO" to p.lilac
}

@Composable
internal fun rememberStudyClock(m: ScreenModel, s: StudyInfo?): Long {
    var now by remember { mutableLongStateOf(m.clockMs()) }
    LaunchedEffect(s?.phase, s?.leftS) {
        while (s?.phase == "focus" || s?.phase == "break") {
            now = m.clockMs()
            delay(500)
        }
        now = m.clockMs()
    }
    return now
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun StudyScreen2(m: ScreenModel, a: ScreenActions, p: Pal, onClose: () -> Unit, modifier: Modifier = Modifier) {
    val s = m.ui.study ?: StudyInfo()
    val now = rememberStudyClock(m, m.ui.study)
    val canAct = m.ui.link == LinkStatus.OPEN
    val left = studyLeft(s, m.ui.studyAt, now)
    val (label, accent) = studyLook(s, p)
    Box(modifier.background(p.bg).testTag("study-screen")) {
        Row(Modifier.fillMaxSize().padding(18.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            // ── Izquierda: el reloj o, sin estudio en marcha, qué estudiar ──
            Column(
                Modifier.weight(1.25f).fillMaxHeight().clip(RoundedCornerShape(30.dp)).background(p.tile).padding(18.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                if (s.phase == "idle") {
                    StartPanel(s, p, canAct, a)
                } else {
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(9.dp).clip(RoundedCornerShape(50)).background(accent))
                        Spacer(Modifier.width(8.dp))
                        Text("$label · ${s.course}", maxLines = 1, style = Type2.label(p.readable(accent)), modifier = Modifier.weight(1f))
                        if (s.round > 0) Text("${s.round} bloque${if (s.round == 1) "" else "s"}", maxLines = 1, style = Type2.body(12.sp, p.ink2))
                    }
                    Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                        val frac = if (s.lengthS > 0) left.toFloat() / s.lengthS else 0f
                        val shown by animateFloatAsState(frac, tween(600), label = "aro")
                        Canvas(Modifier.fillMaxHeight(0.92f).aspectRatio(1f)) {
                            val w = size.minDimension * 0.07f
                            val inset = w / 2
                            drawArc(p.tile2, -90f, 360f, false, Offset(inset, inset), Size(size.width - w, size.height - w), style = Stroke(w))
                            drawArc(accent, -90f, 360f * shown, false, Offset(inset, inset), Size(size.width - w, size.height - w), style = Stroke(w, cap = StrokeCap.Round))
                        }
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(mmss(left), maxLines = 1, style = Type2.num(62.sp, p.ink), modifier = Modifier.testTag("study-left"))
                            Text(
                                if (s.phase == "break") "luego ${s.focusMin} min más" else "de ${s.lengthS / 60} min",
                                maxLines = 1, style = Type2.body(13.sp, p.ink2),
                            )
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(18.dp), verticalAlignment = Alignment.CenterVertically) {
                        RoundBtn("next", 46.dp, p.tile2, p.ink, { a.study("skip", "", s.focusMin, s.breakMin) }, Modifier.testTag("study-skip"))
                        val paused = s.phase == "paused"
                        RoundBtn(
                            if (paused) "play" else "pause", 62.dp, accent, onAccent(accent),
                            { a.study(if (paused) "resume" else "pause", "", s.focusMin, s.breakMin) }, Modifier.testTag("study-pause"),
                        )
                        RoundBtn("stop", 46.dp, p.tile2, p.ink, { a.study("stop", "", s.focusMin, s.breakMin) }, Modifier.testTag("study-stop"))
                    }
                }
            }
            // ── Derecha: lo estudiado y la llama ──
            Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("Estudio", maxLines = 1, style = Type2.body(20.sp, p.ink, FontWeight.Bold))
                    val line = when (s.phase) {
                        "focus" -> "A concentrarse"
                        "break" -> "Descansa un poco"
                        "paused" -> "En pausa"
                        else -> "¿Empezamos?"
                    }
                    VegaSays(Outfit.GLASSES, p.lilac, line, p, Modifier.weight(1f).padding(start = 10.dp, end = 8.dp))
                    RoundBtn("cancel", 34.dp, p.tile2, p.ink, onClose, Modifier.testTag("study-close"))
                }
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    StudyStat("HOY", minutesLabel(s.todayMin), p, Modifier.weight(1f))
                    StudyStat("SEMANA", minutesLabel(s.weekMin), p, Modifier.weight(1f))
                }
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(p.tile).padding(horizontal = 12.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Flame(if (s.streak > 0) (if (s.streakToday) 1f else 0.6f) else 0f, Modifier.size(34.dp), still = true)
                    Spacer(Modifier.width(8.dp))
                    Column {
                        Text(if (s.streak > 0) "${s.streak} ${daysWord(s.streak)} de racha" else "Sin racha de estudio", maxLines = 1, style = Type2.body(15.sp, p.ink, FontWeight.SemiBold))
                        Text(if (s.streakToday) "Hoy ya ardió (25 min o más)" else "Estudia 25 min hoy para encenderla", maxLines = 1, style = Type2.body(12.sp, p.ink2))
                    }
                }
                Column(
                    Modifier.weight(1f).fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(p.tile).padding(12.dp).verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(7.dp),
                ) {
                    Text("ESTA SEMANA POR MATERIA", maxLines = 1, style = Type2.label(p.ink3))
                    if (s.byCourse.isEmpty()) Text("Aún nada esta semana.", style = Type2.body(13.sp, p.ink2))
                    val top = s.byCourse.maxOfOrNull { it.second }?.coerceAtLeast(1) ?: 1
                    s.byCourse.forEach { (course, minutes) ->
                        Column {
                            Row {
                                Text(course, maxLines = 1, style = Type2.body(13.sp, p.ink), modifier = Modifier.weight(1f))
                                Text(minutesLabel(minutes), maxLines = 1, style = Type2.body(13.sp, p.ink2))
                            }
                            Box(Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(50)).background(p.tile2)) {
                                Box(Modifier.fillMaxWidth(minutes.toFloat() / top).fillMaxHeight().clip(RoundedCornerShape(50)).background(p.coral))
                            }
                        }
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun StartPanel(s: StudyInfo, p: Pal, canAct: Boolean, a: ScreenActions) {
    var course by remember { mutableStateOf("") }
    var long by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text("¿Qué estudias?", maxLines = 1, style = Type2.body(20.sp, p.ink, FontWeight.Bold))
        FlowRow(
            Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            (s.courses + "Sin materia").forEach { c ->
                Chip2(c, selected = course == c || (course.isEmpty() && c == "Sin materia"), p = p, accent = p.coral) { course = c }
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("Ritmo", maxLines = 1, style = Type2.label(p.ink3))
            Chip2("25 · 5", selected = !long, p = p, accent = p.lilac) { long = false }
            Chip2("50 · 10", selected = long, p = p, accent = p.lilac) { long = true }
        }
        Box(
            Modifier.fillMaxWidth().height(54.dp).clip(RoundedCornerShape(50)).background(if (canAct) p.coral else p.tile2)
                .clickable(enabled = canAct) {
                    a.study("start", if (course == "Sin materia") "" else course, if (long) 50 else 25, if (long) 10 else 5)
                }
                .testTag("study-start"),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                if (canAct) "Empezar" else "Sin conexión con el PC", maxLines = 1,
                style = Type2.body(17.sp, if (canAct) onAccent(p.coral) else p.ink3, FontWeight.Bold),
            )
        }
    }
}

@Composable
private fun StudyStat(label: String, value: String, p: Pal, modifier: Modifier) {
    Column(modifier.clip(RoundedCornerShape(20.dp)).background(p.tile).padding(horizontal = 14.dp, vertical = 9.dp)) {
        Text(label, maxLines = 1, style = Type2.label(p.ink3))
        Text(value, maxLines = 1, style = Type2.num(26.sp, p.ink))
    }
}

/** La página «Estudio» del mosaico «Ahora»: la cuenta atrás si estudias; si no, lo de hoy y un toque para empezar. */
@Composable
internal fun NowStudy(m: ScreenModel, p: Pal, onOpen: () -> Unit) {
    val s = m.ui.study ?: StudyInfo()
    val now = rememberStudyClock(m, m.ui.study)
    val (label, accent) = studyLook(s, p)
    Row(
        Modifier.fillMaxSize().clickable(onClick = onOpen).padding(start = 18.dp, end = 14.dp, top = 12.dp, bottom = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(if (s.phase == "idle") "ESTUDIO" else "$label · ${s.course}", maxLines = 1, style = Type2.label(p.readable(accent)))
            Spacer(Modifier.height(4.dp))
            if (s.phase == "idle") {
                Text("Toca para empezar", maxLines = 1, style = Type2.body(22.sp, p.ink, FontWeight.SemiBold))
                Text("Hoy ${minutesLabel(s.todayMin)} · semana ${minutesLabel(s.weekMin)}", maxLines = 1, style = Type2.body(13.sp, p.ink2))
            } else {
                Text(mmss(studyLeft(s, m.ui.studyAt, now)), maxLines = 1, style = Type2.num(54.sp, p.ink), modifier = Modifier.testTag("now-study-left"))
                Text("Hoy ${minutesLabel(s.todayMin)}", maxLines = 1, style = Type2.body(13.sp, p.ink2))
            }
        }
        Flame(if (s.streak > 0) (if (s.streakToday) 1f else 0.6f) else 0f, Modifier.size(48.dp), still = true)
    }
}
