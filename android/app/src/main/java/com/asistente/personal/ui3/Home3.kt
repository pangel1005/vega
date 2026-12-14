package com.asistente.personal.ui3

import androidx.compose.animation.Crossfade
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.addOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.asistente.personal.net.LinkStatus
import com.asistente.personal.ui.LayoutArgs
import com.asistente.personal.ui.Text
import com.asistente.personal.ui.attention
import com.asistente.personal.ui.clockTime
import com.asistente.personal.ui.instantPress
import com.asistente.personal.ui.keyState
import com.asistente.personal.ui.led.Mood
import com.asistente.personal.ui.led.countdownText
import com.asistente.personal.ui.liveSession
import com.asistente.personal.ui.livePosition
import com.asistente.personal.ui.lowBattery
import com.asistente.personal.ui.moodLabel
import com.asistente.personal.ui.sessionClock
import com.asistente.personal.ui.timerLeft
import com.asistente.personal.ui2.Face2
import com.asistente.personal.ui2.Ficha
import com.asistente.personal.ui2.HomeTiles
import com.asistente.personal.ui2.Outfit
import com.asistente.personal.ui2.VegaDress
import com.asistente.personal.ui2.lookOf
import com.asistente.personal.ui2.outfitFor
import com.asistente.personal.ui2.palFor
import com.asistente.personal.ui2.pcCalm
import com.asistente.personal.ui2.replyOf
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sin

/*
 * Inicio del aspecto «Cristal» (800 × 360 dp), hecho con las piezas de la pantalla de inicio de iOS:
 *
 *   ┌──────────────────┬─────────────────────────────────┐
 *   │ ◉ Di «Vega»  🎥🎙☾ │ Jueves 22 oct        ┌◯ ◯ ◯────┐ │   la fecha y la hora como en la pantalla de bloqueo;
 *   │                  │ 14:05                └─────────┘ │   el PC como el widget «Baterías» (anillos)
 *   │     la cara      ├─────────────────────────────────┤
 *   │                  │ ahora: música, juego o avisos     │   como una actividad en directo
 *   │ ┌notificación──┐ ├────────┬────────┬────────┬───────┤
 *   │ └──────────────┘ │ widget │ widget │ widget │ widget│   widgets pequeños con su título en color
 *   ├──────────────────┴────────┴────────┴────────┴───────┤
 *   │  iconos de app sobre el fondo, con su nombre en blanco │
 *   └─────────────────────────────────────────────────────┘
 *
 * Mientras Vega te oye, piensa o habla, una luz de colores recorre el borde de la pantalla (`CristalEdge`, como Siri).
 */

@Composable
internal fun ColumnScope.CristalHome(x: LayoutArgs, b: Backdrop, p: Ios) {
    Row(Modifier.weight(1f).fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        FaceWidget(x, b, p, Modifier.weight(0.4f).fillMaxHeight())
        Column(Modifier.weight(0.6f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(Modifier.fillMaxWidth().height(76.dp), verticalAlignment = Alignment.CenterVertically) {
                LockClock(x, p, Modifier.weight(1f))
                PcWidget(x, b, p, Modifier.width(212.dp).fillMaxHeight())
            }
            NowWidget(x, b, p, Modifier.weight(1f).fillMaxWidth())
            SmallWidgets(x, b, p, Modifier.fillMaxWidth().height(62.dp))
        }
    }
    HomeIcons(x, p, Modifier.fillMaxWidth().height(70.dp))
}

/** El material de los widgets de iOS: blanco (o gris oscuro) casi opaco sobre el fondo desenfocado, sin borde. */
private fun Modifier.widget(b: Backdrop, p: Ios, radius: Dp = 22.dp): Modifier = glass(b, Squircle(radius), p.glass, Color.Transparent)

/** El color de Vega según su ánimo, con los colores de iOS (naranja al escuchar, como el punto del micrófono). */
internal fun moodColor(mood: Mood, p: Ios, base: Color?): Color = when (mood) {
    Mood.LISTEN -> p.orange
    Mood.THINK -> p.purple
    Mood.HAPPY -> p.green
    Mood.ERROR, Mood.ALERT -> p.red
    Mood.SLEEP, Mood.OFFLINE -> p.gray
    else -> base ?: if (p.night) Color(0xFF64D2FF) else p.blue
}

// ───────────────────────── la cara ─────────────────────────

@Composable
private fun FaceWidget(x: LayoutArgs, b: Backdrop, p: Ios, modifier: Modifier) {
    val m = x.m
    val ui = m.ui
    val base = when {
        ui.game != null -> m.gameAccent
        ui.media != null -> m.mediaAccent
        else -> null
    }
    val glow by animateColorAsState(moodColor(x.mood, p, base), tween(500), label = "luz")
    val micOn = m.listening && m.micOn
    val linked = ui.link == LinkStatus.OPEN || m.brainOnPhone
    val (who, line, bad) = replyOf(m)

    Box(modifier.widget(b, p).attention(x).testTag("cara")) {
        // De noche, la luz del color de Vega detrás de la cara (de día, sobre el blanco, se vería sucia).
        if (p.night) {
            Box(
                Modifier.fillMaxSize().drawBehind {
                    val c = Offset(size.width * 0.5f, size.height * 0.42f)
                    val r = size.minDimension * 0.6f
                    drawCircle(Brush.radialGradient(listOf(glow.copy(alpha = 0.3f), Color.Transparent), c, r), r, c)
                },
            )
        }
        Column(Modifier.fillMaxSize().padding(start = 14.dp, end = 10.dp, top = 10.dp, bottom = 10.dp)) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Status(x, p, Modifier.weight(1f))
                val cam = ui.camera
                if (cam.available) {
                    // Verde encendida, como el punto de la cámara de iOS.
                    RoundToggle(
                        "camera", cam.on, p.green, p, 30.dp, x.a.toggleCamera,
                        Modifier.graphicsLayer { alpha = if (cam.busy) 0.45f else 1f }
                            .semantics { contentDescription = if (cam.on) "Apagar cámara" else "Encender cámara" },
                    )
                    Spacer(Modifier.width(6.dp))
                }
                // Naranja con el micro abierto, como el punto del micrófono de iOS.
                RoundToggle(
                    "mic", micOn, p.orange, p, 30.dp, x.a.toggleMic,
                    Modifier.graphicsLayer { alpha = if (linked) 1f else 0.4f }
                        .semantics { contentDescription = if (micOn) "Apagar micrófono" else "Encender micrófono" },
                )
                Spacer(Modifier.width(6.dp))
                SleepButton(p, x.a.sleep)
            }
            // La cara, en su propia capa: lo único que se anima a cada fotograma.
            Box(Modifier.weight(1f).fillMaxWidth().graphicsLayer {}) {
                val outfit = if (!VegaDress.on) Outfit.NONE else outfitFor(ui.game != null, ui.study?.phase.let { it != null && it != "idle" }, ui.media?.playing == true)
                val faceTop by animateDpAsState(if (outfit == Outfit.HEADPHONES || outfit == Outfit.HEADSET) 16.dp else 2.dp, Springs.smooth(), label = "cara arriba")
                Face2(
                    mood = x.mood, pulse = m.pulse, pulseAmount = m.pulseAmount, glance = x.glance,
                    ink = if (p.night) glow else Color(0xFF1C1C1E), night = p.night,
                    hot = (ui.telemetry?.gpuTemp ?: 0) >= 78 || m.batteryHeat == com.asistente.personal.ui.BatteryHeat.HOT,
                    low = lowBattery(m.battery, m.charging), game = ui.game != null,
                    modifier = Modifier.fillMaxSize().padding(start = 10.dp, end = 10.dp, top = faceTop, bottom = 4.dp),
                    outfit = outfit,
                    bob = outfit == Outfit.HEADPHONES && x.mood == Mood.IDLE,
                    confirming = m.ui.pending != null,
                )
            }
            if (line.isNotEmpty()) Notice(p, ui.assistant.ifEmpty { "Vega" }, who, line, bad, x.onChat)
        }
    }
}

/**
 * Lo que hace Vega, como el título de un widget: su icono y una palabra en su color. Al oírte o hablar, unas ondas; al
 * pensar, puntos; si corre un temporizador, su cuenta atrás al lado (en naranja, como el de iOS).
 */
@Composable
private fun Status(x: LayoutArgs, p: Ios, modifier: Modifier) {
    val m = x.m
    val mood = x.mood
    val confirming = m.ui.pending != null
    val color = if (mood == Mood.IDLE) p.label else moodColor(mood, p, null)
    val timer = timerLeft(m)
    Row(modifier.testTag("estado"), verticalAlignment = Alignment.CenterVertically) {
        VegaMini(if (confirming) p.red else if (mood == Mood.IDLE) p.blue else moodColor(mood, p, null), 22.dp)
        Spacer(Modifier.width(7.dp))
        Text(
            if (confirming) "Confirma · ${x.secondsLeft}" else moodLabel(mood, m.ui.assistant), maxLines = 1,
            style = T3.text(15.sp, if (confirming) p.red else color, FontWeight.SemiBold),
        )
        when (mood) {
            Mood.LISTEN, Mood.TALK -> {
                Spacer(Modifier.width(7.dp))
                Bars(if (mood == Mood.LISTEN) p.orange else p.blue)
            }
            Mood.THINK -> {
                Spacer(Modifier.width(7.dp))
                Dots(p.purple)
            }
            else -> {}
        }
        if (timer != null && !confirming) {
            Spacer(Modifier.width(8.dp))
            Text(countdownText(timer), maxLines = 1, style = T3.text(15.sp, p.orange, FontWeight.SemiBold))
        }
    }
}

/** Dormir pide mantener el dedo medio segundo (un roce no duerme a Vega). */
@Composable
private fun SleepButton(p: Ios, onSleep: () -> Unit) {
    val pressed = remember { mutableStateOf(false) }
    val s by animateFloatAsState(if (pressed.value) 0.88f else 1f, Springs.snappy(), label = "dormir")
    Box(
        Modifier.size(30.dp).graphicsLayer {
            scaleX = s
            scaleY = s
        }.clip(CircleShape).background(p.label.copy(alpha = if (p.night) 0.14f else 0.07f))
            .instantPress(enabled = true, pressed = pressed, onPress = {}, onLongPress = onSleep)
            .semantics { contentDescription = "Dormir (mantén pulsado)" },
        contentAlignment = Alignment.Center,
    ) { Symbol("sleep", p.label, 15.dp) }
}

/** Cuatro barras que suben y bajan (oír o hablar). */
@Composable
private fun Bars(color: Color) {
    val t = rememberInfiniteTransition(label = "ondas")
    val ph by t.animateFloat(0f, 1f, infiniteRepeatable(tween(900, easing = LinearEasing)), label = "fase")
    Canvas(Modifier.size(17.dp, 14.dp)) {
        val bw = size.width / 7f
        repeat(4) { i ->
            val v = 0.3f + 0.7f * abs(sin((ph + i * 0.27f) * 2 * PI)).toFloat()
            val bh = size.height * v
            drawRoundRect(color, Offset(i * bw * 2f, (size.height - bh) / 2), Size(bw, bh), CornerRadius(bw / 2))
        }
    }
}

/** Tres puntos que se encienden por turnos (pensar). */
@Composable
private fun Dots(color: Color) {
    val t = rememberInfiniteTransition(label = "puntos")
    val ph by t.animateFloat(0f, 3f, infiniteRepeatable(tween(1100, easing = LinearEasing)), label = "fase")
    Canvas(Modifier.size(20.dp, 8.dp)) {
        val r = size.height / 2
        repeat(3) { i ->
            val on = (1f - abs(ph - i - 0.5f).coerceAtMost(1f))
            drawCircle(color.copy(alpha = 0.35f + 0.65f * on), r, Offset(r + i * (size.width - 2 * r) / 2, r))
        }
    }
}

/**
 * La luz de colores del borde de la pantalla (como la de Siri): un degradado circular naranja, rosa, morado y azul que gira
 * despacio, dibujado por dentro del borde en tres trazos (ancho y tenue, medio, fino y vivo) para que parezca que brilla.
 * Solo se dibuja mientras Vega te oye, piensa o habla.
 */
@Composable
internal fun CristalEdge(mood: Mood, modifier: Modifier = Modifier) {
    val active = mood == Mood.LISTEN || mood == Mood.THINK || mood == Mood.TALK
    val strength by animateFloatAsState(if (active) 1f else 0f, Springs.smooth(), label = "borde")
    if (strength < 0.01f) return
    val t = rememberInfiniteTransition(label = "siri")
    val turn by t.animateFloat(0f, 360f, infiniteRepeatable(tween(5200, easing = LinearEasing)), label = "giro")
    val colors = remember {
        intArrayOf(0xFFFF9F0A.toInt(), 0xFFFF375F.toInt(), 0xFFBF5AF2.toInt(), 0xFF0A84FF.toInt(), 0xFF64D2FF.toInt(), 0xFFFF9F0A.toInt())
    }
    Canvas(modifier.testTag("siri")) {
        val c = center
        val shader = android.graphics.SweepGradient(c.x, c.y, colors, null).apply {
            setLocalMatrix(android.graphics.Matrix().apply { setRotate(turn, c.x, c.y) })
        }
        val brush = androidx.compose.ui.graphics.ShaderBrush(shader)
        val path = androidx.compose.ui.graphics.Path().apply { addOutline(Squircle(26.dp).createOutline(size, layoutDirection, this@Canvas)) }
        clipPath(path) {
            drawPath(path, brush, alpha = 0.25f * strength, style = Stroke(34.dp.toPx()))
            drawPath(path, brush, alpha = 0.5f * strength, style = Stroke(14.dp.toPx()))
            drawPath(path, brush, alpha = strength, style = Stroke(5.dp.toPx()))
        }
    }
}

/** Lo que dice Vega, como una notificación de iOS: su icono, su nombre, «ahora» y el texto. */
@Composable
private fun Notice(p: Ios, name: String, who: String, line: String, bad: Boolean, onOpen: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().clip(Squircle(18.dp))
            .background(if (p.night) Color.White.copy(alpha = 0.09f) else Color(0xFF767680).copy(alpha = 0.1f))
            .clickable(onClick = onOpen).padding(start = 12.dp, end = 12.dp, top = 8.dp, bottom = 9.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            VegaMini(if (bad) p.red else p.blue, 18.dp)
            Spacer(Modifier.width(7.dp))
            Text(name, maxLines = 1, style = T3.text(13.sp, p.label, FontWeight.SemiBold), modifier = Modifier.weight(1f))
            Text("ahora", maxLines = 1, style = T3.text(12.sp, p.label2))
        }
        Spacer(Modifier.height(3.dp))
        if (who.isNotEmpty()) Text(who, maxLines = 1, style = T3.text(14.sp, if (bad) p.red else p.label, FontWeight.SemiBold))
        Text(line, maxLines = if (who.isEmpty()) 3 else 2, style = T3.text(14.sp, p.label, line = 18.sp))
    }
}

/** El icono de Vega en pequeño: sus dos ojos de cápsula sobre su color. */
@Composable
internal fun VegaMini(color: Color, size: Dp) {
    Box(
        Modifier.size(size).clip(Squircle(size * 0.225f)).background(Brush.verticalGradient(listOf(color.lighter(), color))),
        contentAlignment = Alignment.Center,
    ) { Symbol("vega", Color.White, size) }
}

// ───────────────────────── la hora y el PC ─────────────────────────

/** La fecha encima de la hora, como en la pantalla de bloqueo. */
@Composable
private fun LockClock(x: LayoutArgs, p: Ios, modifier: Modifier) {
    val m = x.m
    Column(modifier.padding(start = 4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(m.date.replaceFirstChar { it.uppercase() }, maxLines = 1, style = T3.onWall(15.sp, Color.White.copy(alpha = 0.92f)))
            val link = when (m.ui.link) {
                LinkStatus.OPEN -> null
                LinkStatus.CONNECTING -> "Conectando…"
                LinkStatus.RECONNECTING -> "Reconectando…"
                LinkStatus.DENIED -> "Sin permiso"
            }
            if (link != null && !m.brainOnPhone) {
                Spacer(Modifier.width(8.dp))
                Text(link, maxLines = 1, style = T3.onWall(14.sp, p.yellow))
            }
            if (m.updateAvailable) {
                Spacer(Modifier.width(8.dp))
                Text(
                    "Actualizar", maxLines = 1, style = T3.text(12.sp, Color.White, FontWeight.SemiBold),
                    modifier = Modifier.clip(RoundedCornerShape(50)).background(p.blue).tap(onClick = x.a.update).padding(horizontal = 10.dp, vertical = 3.dp),
                )
            }
        }
        Text(m.clock, maxLines = 1, style = T3.clock(52.sp, Color.White))
    }
}

/** El PC como el widget «Baterías» de iOS: tres anillos (procesador, gráfica y memoria) con su cifra debajo. */
@Composable
private fun PcWidget(x: LayoutArgs, b: Backdrop, p: Ios, modifier: Modifier) {
    val ui = x.m.ui
    val t = ui.telemetry
    val gaming = ui.game != null
    fun level(f: Float) = when {
        f >= 0.9f -> p.red
        f >= 0.75f -> p.orange
        else -> p.green
    }
    val load = t?.let { if (gaming) it.gpuUtil ?: it.cpu else it.cpu }
    val cpu = load?.let { it / 100f }
    val temp = t?.gpuTemp?.let { ((it - 30) / 60f).coerceIn(0f, 1f) }
    val ram = t?.let { if (it.ramTotal > 0) (it.ramUsed / it.ramTotal).toFloat() else null }
    val calm = pcCalm(t, gaming)
    val numbers = t?.let { "${it.cpu} %" + (it.gpuTemp?.let { g -> " · $g°" } ?: "") } ?: "sin datos"
    Box(
        modifier.widget(b, p).tap(scaleTo = 0.96f, onClick = x.onMesa)
            .semantics { contentDescription = "El PC: " + (if (calm) "va bien, " else "atento, ") + numbers }.testTag("pc"),
    ) {
        Row(Modifier.fillMaxSize().padding(horizontal = 8.dp), horizontalArrangement = Arrangement.SpaceEvenly, verticalAlignment = Alignment.CenterVertically) {
            Gauge(cpu, cpu?.let { level(it) } ?: p.gray, "chip", load?.let { "$it %" } ?: "—", p)
            Gauge(temp, temp?.let { level(it) } ?: p.gray, "thermo", t?.gpuTemp?.let { "$it°" } ?: "—", p)
            Gauge(ram, ram?.let { level(it) } ?: p.gray, "memory", ram?.let { "${(it * 100).toInt()} %" } ?: "—", p)
        }
        val notes = ui.pcNotes.size
        if (notes > 0) {
            Badge(
                notes, p,
                Modifier.align(Alignment.TopEnd).offset(4.dp, (-4).dp).clickable(onClick = x.onOpenNotes)
                    .semantics { contentDescription = "Avisos del PC: $notes" },
            )
        }
    }
}

@Composable
private fun Gauge(f: Float?, color: Color, icon: String, value: String, p: Ios) {
    val fill by animateFloatAsState((f ?: 0f).coerceIn(0f, 1f), Springs.smooth(), label = "anillo")
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Box(
            Modifier.size(42.dp).drawBehind {
                val w = 4.dp.toPx()
                val arc = Size(size.width - w, size.height - w)
                val at = Offset(w / 2, w / 2)
                drawArc(p.label.copy(alpha = 0.1f), 0f, 360f, false, at, arc, style = Stroke(w))
                if (fill > 0f) drawArc(color, -90f, 360f * fill.coerceAtLeast(0.03f), false, at, arc, style = Stroke(w, cap = StrokeCap.Round))
            },
            contentAlignment = Alignment.Center,
        ) { Symbol(icon, p.label, 17.dp) }
        Spacer(Modifier.height(3.dp))
        Text(value, maxLines = 1, style = T3.text(12.sp, p.label, FontWeight.SemiBold))
    }
}

// ───────────────────────── ahora ─────────────────────────

private enum class Now { GAME, MUSIC, ALERTS }

/** Lo que pasa ahora, como una actividad en directo de iOS: el juego, la música o los avisos que vienen. */
@Composable
private fun NowWidget(x: LayoutArgs, b: Backdrop, p: Ios, modifier: Modifier) {
    val ui = x.m.ui
    val now = when {
        ui.game != null -> Now.GAME
        ui.media != null -> Now.MUSIC
        else -> Now.ALERTS
    }
    Box(modifier.widget(b, p).testTag("ahora")) {
        Crossfade(now, animationSpec = tween(260), label = "ahora") { k ->
            when (k) {
                Now.GAME -> NowGame3(x, p)
                Now.MUSIC -> NowMusic3(x, p)
                Now.ALERTS -> NowAlerts3(x, p)
            }
        }
    }
}

/** La portada (o un degradado de su color con un dibujo), con esquinas continuas y una sombra suave. */
@Composable
private fun Cover3(art: ImageBitmap?, accent: Color, glyph: String, size: Dp) {
    Box(
        Modifier.size(size).shadow(6.dp, Squircle(12.dp), clip = false).clip(Squircle(12.dp))
            .background(Brush.linearGradient(listOf(accent.lighter(0.3f), accent))),
        contentAlignment = Alignment.Center,
    ) {
        if (art != null) Image(art, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop) else Symbol(glyph, Color.White, size * 0.42f)
    }
}

/** El título de un widget de iOS: un símbolo y una palabra en el color del widget. */
@Composable
private fun WidgetTitle(icon: String, text: String, color: Color, modifier: Modifier = Modifier) {
    Row(modifier, verticalAlignment = Alignment.CenterVertically) {
        Symbol(icon, color, 14.dp)
        Spacer(Modifier.width(5.dp))
        Text(text, maxLines = 1, style = T3.text(13.sp, color, FontWeight.SemiBold))
    }
}

@Composable
private fun NowMusic3(x: LayoutArgs, p: Ios) {
    val m = x.m
    val ui = m.ui
    val media = ui.media ?: return
    val pos = livePosition(media, ui.mediaAt, m.clockMs)
    val frac = if (media.duration > 0) (pos / media.duration).toFloat() else 0f
    Row(
        Modifier.fillMaxSize().tap(scaleTo = 0.98f, onClick = x.onOpenMusic).padding(12.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(13.dp),
    ) {
        Cover3(m.mediaArt, m.mediaAccent, "note", 76.dp)
        Column(Modifier.weight(1f)) {
            Text(media.title, maxLines = 1, style = T3.text(17.sp, p.label, FontWeight.SemiBold))
            Text(media.artist, maxLines = 1, style = T3.text(15.sp, p.label2))
            Spacer(Modifier.height(9.dp))
            Progress(frac, p.label.copy(alpha = 0.8f), p.label.copy(alpha = 0.13f), Modifier.fillMaxWidth(), h = 5.dp)
            Row(Modifier.fillMaxWidth().padding(top = 4.dp)) {
                Text(clockTime(pos), maxLines = 1, style = T3.text(11.sp, p.label2, FontWeight.Medium))
                Spacer(Modifier.weight(1f))
                Text("-" + clockTime((media.duration - pos).coerceAtLeast(0.0)), maxLines = 1, style = T3.text(11.sp, p.label2, FontWeight.Medium))
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Glyph("prev", p.label, 24.dp, "Anterior") { x.a.mediaControl("previous") }
            Glyph(if (media.playing) "pause" else "play-solid", p.label, 30.dp, if (media.playing) "Pausar" else "Reproducir") { x.a.mediaControl("play_pause") }
            Glyph("next", p.label, 24.dp, "Siguiente") { x.a.mediaControl("next") }
        }
    }
}

/** Un símbolo que se puede tocar (con un área de toque más grande que él). */
@Composable
private fun Glyph(icon: String, color: Color, size: Dp, description: String, onClick: () -> Unit) {
    Box(Modifier.size(44.dp).tap(scaleTo = 0.82f, onClick = onClick).semantics { contentDescription = description }, contentAlignment = Alignment.Center) {
        Symbol(icon, color, size)
    }
}

@Composable
private fun NowGame3(x: LayoutArgs, p: Ios) {
    val m = x.m
    val ui = m.ui
    val game = ui.game ?: return
    val seconds = liveSession(game, ui.gameAt, m.clockMs, tickMs = 15_000)
    val match = game.match
    val t = ui.telemetry
    Row(
        Modifier.fillMaxSize().tap(scaleTo = 0.98f, onClick = x.onOpenGame).padding(12.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(13.dp),
    ) {
        Cover3(m.gameArt, m.gameAccent, "pad", 76.dp)
        Column(Modifier.weight(1f)) {
            WidgetTitle("pad", game.source, p.red)
            Text(game.name, maxLines = 1, style = T3.text(17.sp, p.label, FontWeight.SemiBold))
            Spacer(Modifier.height(8.dp))
            Row(Modifier.fillMaxWidth()) {
                Text("Gráfica", maxLines = 1, style = T3.text(12.sp, p.label2))
                Spacer(Modifier.weight(1f))
                val gpu = t?.gpuUtil?.let { "$it %" } ?: "—"
                Text(gpu + (t?.gpuTemp?.let { " · $it°" } ?: ""), maxLines = 1, style = T3.text(12.sp, p.label, FontWeight.SemiBold))
            }
            Spacer(Modifier.height(4.dp))
            Progress((t?.gpuUtil ?: 0) / 100f, m.gameAccent, p.label.copy(alpha = 0.13f), Modifier.fillMaxWidth(), h = 5.dp)
        }
        Column(horizontalAlignment = Alignment.End) {
            if (match != null && match.score.isNotEmpty()) {
                Text(match.score, maxLines = 1, style = T3.title(30.sp, p.label, FontWeight.SemiBold))
                Text(match.title, maxLines = 1, style = T3.text(12.sp, p.label2))
            } else {
                Text(sessionClock(seconds), maxLines = 1, style = T3.title(30.sp, p.label, FontWeight.SemiBold))
                Text("de partida", maxLines = 1, style = T3.text(12.sp, p.label2))
            }
        }
    }
}

@Composable
private fun NowAlerts3(x: LayoutArgs, p: Ios) {
    val m = x.m
    val list = m.ui.telemetry?.upcoming.orEmpty()
    val next = list.firstOrNull()
    val local = timerLeft(m)
    Row(Modifier.fillMaxSize().padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 12.dp), horizontalArrangement = Arrangement.spacedBy(16.dp)) {
        Column(Modifier.weight(1f).fillMaxHeight()) {
            val timer = next == null || next.kind == "timer"
            WidgetTitle(if (timer) "timer" else "bell", if (next == null && local == null) "Avisos" else if (timer) "Temporizador" else "Recordatorio", p.orange)
            Spacer(Modifier.weight(1f))
            when {
                next != null || local != null -> {
                    Text(
                        countdownText(if (next != null) next.dueIn - x.elapsed else local ?: 0), maxLines = 1,
                        style = T3.title(38.sp, p.label, FontWeight.SemiBold),
                    )
                    if (next != null && next.kind != "timer") Text(next.text, maxLines = 1, style = T3.text(14.sp, p.label2))
                }
                m.ui.link != LinkStatus.OPEN -> {
                    Text("Sin conexión", maxLines = 1, style = T3.title(24.sp, p.label, FontWeight.SemiBold))
                    Text("Los avisos vuelven con el PC", maxLines = 1, style = T3.text(14.sp, p.label2))
                }
                else -> {
                    Text("Nada pendiente", maxLines = 1, style = T3.title(24.sp, p.label, FontWeight.SemiBold))
                    Text("Pídeme un temporizador o un aviso", maxLines = 1, style = T3.text(14.sp, p.label2))
                }
            }
        }
        if (list.size > 1) {
            // Lo que viene después, una línea cada uno (como en Recordatorios).
            Column(Modifier.weight(0.95f).fillMaxHeight(), verticalArrangement = Arrangement.Center) {
                list.drop(1).take(2).forEachIndexed { i, u ->
                    if (i > 0) Box(Modifier.fillMaxWidth().padding(start = 22.dp).height(1.dp).background(p.separator))
                    Row(Modifier.padding(vertical = 9.dp), verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(14.dp).drawBehind { drawCircle(if (u.kind == "timer") p.orange else p.blue, style = Stroke(1.6.dp.toPx())) })
                        Spacer(Modifier.width(8.dp))
                        Text(if (u.kind == "timer") "Temporizador" else u.text, maxLines = 1, style = T3.text(14.sp, p.label), modifier = Modifier.weight(1f))
                        Spacer(Modifier.width(8.dp))
                        Text(countdownText(u.dueIn - x.elapsed), maxLines = 1, style = T3.text(14.sp, p.label2))
                    }
                }
            }
        }
    }
}

// ───────────────────────── widgets pequeños ─────────────────────────

private fun Ios.fichaColor(f: Ficha): Color = when (f) {
    Ficha.MOODLE -> blue
    Ficha.GASTOS -> green
    Ficha.ESTUDIO -> indigo
    Ficha.GYM -> orange
    Ficha.PC -> teal
}

/** Las fichas elegidas, como widgets pequeños de iOS: el título en su color arriba y el valor grande debajo. */
@Composable
private fun SmallWidgets(x: LayoutArgs, b: Backdrop, p: Ios, modifier: Modifier) {
    val pal = palFor(x.m.clock)
    Row(modifier.testTag("fichas"), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        HomeTiles.list.forEach { f ->
            val l = lookOf(f, x, pal)
            val color = p.fichaColor(f)
            Column(
                Modifier.weight(1f).fillMaxHeight().widget(b, p, 18.dp).tap(scaleTo = 0.95f, onClick = l.onOpen)
                    .padding(start = 11.dp, end = 8.dp, top = 8.dp, bottom = 7.dp)
                    .semantics { contentDescription = "${l.name}: ${l.value}" }.testTag("ficha-${f.key}"),
            ) {
                WidgetTitle(l.icon, l.name, color)
                Spacer(Modifier.weight(1f))
                Row(verticalAlignment = Alignment.Bottom) {
                    Text(l.value, maxLines = 1, style = T3.text(17.sp, p.label, FontWeight.SemiBold))
                    if (l.sub.isNotEmpty()) {
                        Spacer(Modifier.width(5.dp))
                        Text(l.sub, maxLines = 1, style = T3.text(12.sp, if (l.alert) p.red else p.label2), modifier = Modifier.padding(bottom = 1.dp))
                    }
                }
            }
        }
    }
}

// ───────────────────────── iconos ─────────────────────────

/** Los botones rápidos como iconos de app sobre el fondo, con su nombre en blanco debajo (como la pantalla de inicio). */
@Composable
private fun HomeIcons(x: LayoutArgs, p: Ios, modifier: Modifier) {
    val m = x.m
    val ui = m.ui
    Row(modifier, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceEvenly) {
        ui.actions.filter { it.quick }.take(6).forEach { a ->
            val s = keyState(a, ui.media)
            HomeIcon(
                p, s.label, a.icon, m.icons[a.id], p.tone(a.color), enabled = x.canAct,
                confirming = ui.pending?.id == a.id, secondsLeft = x.secondsLeft, onClick = { x.press(a.id) },
            )
        }
        HomeIcon(p, "Mesa", "sliders", null, p.indigo, enabled = true, confirming = false, secondsLeft = 0, onClick = x.onMesa, tag = "dock-mesa")
        HomeIcon(p, "Ajustes", "gear", null, Color(0xFF8E8E93), enabled = true, confirming = false, secondsLeft = 0, onClick = x.onMore, tag = "dock-mas")
    }
}

@Composable
private fun HomeIcon(
    p: Ios, label: String, icon: String, bitmap: ImageBitmap?, color: Color, enabled: Boolean,
    confirming: Boolean, secondsLeft: Int, onClick: () -> Unit, tag: String? = null,
) {
    val pressed = remember { mutableStateOf(false) }
    val s by animateFloatAsState(if (pressed.value) 0.86f else 1f, Springs.snappy(), label = "icono")
    val size = 50.dp
    Column(
        Modifier.width(84.dp).graphicsLayer { alpha = if (enabled || confirming) 1f else 0.45f }
            .instantPress(enabled = enabled, pressed = pressed, onPress = onClick)
            .then(if (tag != null) Modifier.testTag(tag) else Modifier),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            Modifier.graphicsLayer {
                scaleX = s
                scaleY = s
            },
        ) {
            if (confirming) {
                Box(
                    Modifier.size(size).clip(Squircle(size * 0.225f)).background(Brush.verticalGradient(listOf(p.red.lighter(), p.red))),
                    contentAlignment = Alignment.Center,
                ) { Text("$secondsLeft", maxLines = 1, style = T3.title(24.sp, Color.White, FontWeight.SemiBold)) }
            } else {
                AppIcon(icon, bitmap, color, size)
            }
            // Al pulsar, el icono se oscurece un poco (como en iOS).
            if (pressed.value) Box(Modifier.size(size).clip(Squircle(size * 0.225f)).background(Color.Black.copy(alpha = 0.22f)))
        }
        Spacer(Modifier.height(4.dp))
        Text(
            if (confirming) "¿Seguro?" else label, maxLines = 1,
            style = T3.onWall(12.sp, Color.White, if (confirming) FontWeight.Bold else FontWeight.Medium),
        )
    }
}
