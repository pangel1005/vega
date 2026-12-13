package com.asistente.personal.ui3

import androidx.compose.animation.Crossfade
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.animateContentSize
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
import androidx.compose.foundation.layout.widthIn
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
import com.asistente.personal.ui2.Icon2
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
 * Inicio del aspecto «Cristal» (800 × 360 dp), como una pantalla de inicio de iOS con widgets:
 *
 *   ┌──────────────────┬─────────────────────────────────┐
 *   │ (isla)    🎥 🎙 ☾ │ 14:05                 ┌PC bien──┐ │
 *   │                  │ jueves 22 oct         └─────────┘ │
 *   │     la cara      ├─────────────────────────────────┤
 *   │                  │ ahora: música, juego o avisos     │
 *   │ ┌notificación──┐ ├────────┬────────┬────────┬───────┤
 *   │ └──────────────┘ │ ficha  │ ficha  │ ficha  │ ficha │
 *   ├──────────────────┴────────┴────────┴────────┴───────┤
 *   │  dock: iconos de app con su nombre · Mesa · Ajustes  │
 *   └─────────────────────────────────────────────────────┘
 *
 * Todo lo de encima del fondo es cristal; la hora va directamente sobre el fondo, como en la pantalla de bloqueo.
 * La isla negra de arriba a la izquierda cambia de forma con lo que hace Vega (escucha, piensa, habla…).
 */

@Composable
internal fun ColumnScope.CristalHome(x: LayoutArgs, b: Backdrop, p: Ios) {
    Row(Modifier.weight(1f).fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        FaceWidget(x, b, p, Modifier.weight(0.4f).fillMaxHeight())
        Column(Modifier.weight(0.6f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(Modifier.fillMaxWidth().height(74.dp), verticalAlignment = Alignment.CenterVertically) {
                ClockBlock(x, p, Modifier.weight(1f))
                PcWidget(x, b, p, Modifier.width(200.dp).fillMaxHeight())
            }
            NowWidget(x, b, p, Modifier.weight(1f).fillMaxWidth())
            FichasRow3(x, b, p, Modifier.fillMaxWidth().height(62.dp))
        }
    }
    Dock3(x, b, p, Modifier.fillMaxWidth().height(78.dp))
}

/** El velo de los paneles: un brillo leve arriba (más de día) y el borde de luz. */
private fun Modifier.panel(b: Backdrop, p: Ios, radius: Dp): Modifier =
    glass(b, Squircle(radius), p.glass, p.rim, sheen = if (p.night) 0.06f else 0.2f)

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

    Box(modifier.panel(b, p, 30.dp).attention(x).testTag("cara")) {
        // De noche, la luz del color de Vega detrás de la cara (de día, sobre el cristal claro, se vería gris).
        if (p.night) {
            Box(
                Modifier.fillMaxSize().drawBehind {
                    val c = Offset(size.width * 0.5f, size.height * 0.42f)
                    val r = size.minDimension * 0.6f
                    drawCircle(Brush.radialGradient(listOf(glow.copy(alpha = 0.34f), Color.Transparent), c, r), r, c)
                },
            )
        }
        // Mientras te oye, piensa o habla, el borde se enciende con una luz de colores que gira (como Siri).
        val active = x.mood == Mood.LISTEN || x.mood == Mood.THINK || x.mood == Mood.TALK
        val edge by animateFloatAsState(if (active) 1f else 0f, Springs.smooth(), label = "borde")
        if (edge > 0.01f) SiriEdge(edge, 30.dp, Modifier.fillMaxSize())
        Column(Modifier.fillMaxSize().padding(10.dp)) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Island(x, p, Modifier.widthIn(max = 180.dp))
                Spacer(Modifier.weight(1f))
                val cam = ui.camera
                if (cam.available) {
                    // Verde encendida, como el punto de la cámara de iOS.
                    RoundToggle(
                        "camera", cam.on, p.green, p, 32.dp, x.a.toggleCamera,
                        Modifier.graphicsLayer { alpha = if (cam.busy) 0.45f else 1f }
                            .semantics { contentDescription = if (cam.on) "Apagar cámara" else "Encender cámara" },
                    )
                    Spacer(Modifier.width(6.dp))
                }
                // Naranja con el micro abierto, como el punto del micrófono de iOS.
                RoundToggle(
                    "mic", micOn, p.orange, p, 32.dp, x.a.toggleMic,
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
                )
            }
            if (line.isNotEmpty()) Notice(p, ui.assistant.ifEmpty { "Vega" }, who, line, bad, x.onChat)
        }
    }
}

/** Dormir pide mantener el dedo medio segundo (un roce no duerme a Vega). */
@Composable
private fun SleepButton(p: Ios, onSleep: () -> Unit) {
    val pressed = remember { mutableStateOf(false) }
    val s by animateFloatAsState(if (pressed.value) 0.88f else 1f, Springs.snappy(), label = "dormir")
    Box(
        Modifier.size(32.dp).graphicsLayer {
            scaleX = s
            scaleY = s
        }.clip(CircleShape).background(p.label.copy(alpha = if (p.night) 0.14f else 0.08f))
            .instantPress(enabled = true, pressed = pressed, onPress = {}, onLongPress = onSleep)
            .semantics { contentDescription = "Dormir (mantén pulsado)" },
        contentAlignment = Alignment.Center,
    ) { Icon2("sleep", p.label, 15.dp) }
}

/**
 * La isla: una pastilla negra que cambia de forma con lo que hace Vega (como la isla dinámica de iOS). Dentro, un punto
 * naranja si escucha la palabra, ondas al oírte o hablar, puntos al pensar… y, si corre un temporizador, su cuenta atrás.
 */
@Composable
private fun Island(x: LayoutArgs, p: Ios, modifier: Modifier) {
    val m = x.m
    val mood = x.mood
    val tint = moodColor(mood, p, null)
    val timer = timerLeft(m)
    val confirming = m.ui.pending != null
    Row(
        modifier.animateContentSize(Springs.bouncy()).height(32.dp).clip(RoundedCornerShape(50)).background(Color.Black)
            .padding(start = 11.dp, end = 13.dp).testTag("isla"),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        when (mood) {
            Mood.LISTEN, Mood.TALK -> Bars(if (mood == Mood.LISTEN) p.orange else Color(0xFF64D2FF))
            Mood.THINK -> Dots(p.purple)
            Mood.HAPPY -> Icon2("check", p.green, 14.dp)
            else -> Box(Modifier.size(8.dp).background(if (mood == Mood.IDLE) p.orange else tint, CircleShape))
        }
        Spacer(Modifier.width(8.dp))
        val text = if (confirming) "Confirma · ${x.secondsLeft}" else moodLabel(mood, m.ui.assistant)
        Text(text, maxLines = 1, style = T3.text(13.sp, Color.White, FontWeight.SemiBold))
        if (timer != null && !confirming) {
            Spacer(Modifier.width(10.dp))
            Text(countdownText(timer), maxLines = 1, style = T3.text(13.sp, p.orange, FontWeight.SemiBold))
        }
    }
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
 * La luz de colores del borde (como la de Siri): un degradado circular naranja, rosa, morado y azul que gira despacio,
 * dibujado por dentro del borde en tres trazos (ancho y tenue, medio, fino y vivo) para que parezca que brilla.
 */
@Composable
private fun SiriEdge(strength: Float, radius: Dp, modifier: Modifier) {
    val t = rememberInfiniteTransition(label = "siri")
    val turn by t.animateFloat(0f, 360f, infiniteRepeatable(tween(5200, easing = LinearEasing)), label = "giro")
    val colors = remember {
        intArrayOf(0xFFFF9F0A.toInt(), 0xFFFF375F.toInt(), 0xFFBF5AF2.toInt(), 0xFF0A84FF.toInt(), 0xFF64D2FF.toInt(), 0xFFFF9F0A.toInt())
    }
    Canvas(modifier) {
        val c = center
        val shader = android.graphics.SweepGradient(c.x, c.y, colors, null).apply {
            setLocalMatrix(android.graphics.Matrix().apply { setRotate(turn, c.x, c.y) })
        }
        val brush = androidx.compose.ui.graphics.ShaderBrush(shader)
        val path = androidx.compose.ui.graphics.Path().apply {
            addOutline(Squircle(radius).createOutline(size, layoutDirection, this@Canvas))
        }
        clipPath(path) {
            drawPath(path, brush, alpha = 0.22f * strength, style = Stroke(22.dp.toPx()))
            drawPath(path, brush, alpha = 0.45f * strength, style = Stroke(10.dp.toPx()))
            drawPath(path, brush, alpha = strength, style = Stroke(4.dp.toPx()))
        }
    }
}

/** Lo que dice Vega, como una notificación de iOS: su icono, su nombre, «ahora» y el texto. */
@Composable
private fun Notice(p: Ios, name: String, who: String, line: String, bad: Boolean, onOpen: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().clip(Squircle(18.dp))
            .background(if (p.night) Color.White.copy(alpha = 0.1f) else Color.White.copy(alpha = 0.7f))
            .clickable(onClick = onOpen).padding(start = 11.dp, end = 11.dp, top = 7.dp, bottom = 8.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            VegaMini(if (bad) p.red else p.blue, 16.dp)
            Spacer(Modifier.width(6.dp))
            Text(name.uppercase(), maxLines = 1, style = T3.caps(p.label2), modifier = Modifier.weight(1f))
            Text("ahora", maxLines = 1, style = T3.text(11.sp, p.label3))
        }
        Spacer(Modifier.height(3.dp))
        if (who.isNotEmpty()) Text(who, maxLines = 1, style = T3.text(13.sp, if (bad) p.red else p.label, FontWeight.SemiBold))
        Text(line, maxLines = if (who.isEmpty()) 3 else 2, style = T3.text(14.sp, p.label, line = 18.sp))
    }
}

/** El icono de Vega en pequeño: sus dos ojos de cápsula sobre su color. */
@Composable
internal fun VegaMini(color: Color, size: Dp) {
    Canvas(Modifier.size(size).clip(Squircle(size * 0.25f)).background(Brush.verticalGradient(listOf(color.lighter(), color)))) {
        val w = this.size.width
        val ew = w * 0.17f
        val eh = w * 0.36f
        drawRoundRect(Color.White, Offset(w * 0.27f, w * 0.27f), Size(ew, eh), CornerRadius(ew / 2))
        drawRoundRect(Color.White, Offset(w * 0.56f, w * 0.27f), Size(ew, eh), CornerRadius(ew / 2))
    }
}

// ───────────────────────── la hora y el PC ─────────────────────────

@Composable
private fun ClockBlock(x: LayoutArgs, p: Ios, modifier: Modifier) {
    val m = x.m
    Column(modifier.padding(start = 6.dp)) {
        Text(m.clock, maxLines = 1, style = T3.clock(50.sp, Color.White))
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
                Text(link, maxLines = 1, style = T3.onWall(13.sp, p.yellow))
            }
            if (m.updateAvailable) {
                Spacer(Modifier.width(8.dp))
                Text(
                    "Actualizar", maxLines = 1, style = T3.text(12.sp, Color.White, FontWeight.SemiBold),
                    modifier = Modifier.clip(RoundedCornerShape(50)).background(p.blue).tap(onClick = x.a.update).padding(horizontal = 10.dp, vertical = 3.dp),
                )
            }
        }
    }
}

@Composable
private fun PcWidget(x: LayoutArgs, b: Backdrop, p: Ios, modifier: Modifier) {
    val ui = x.m.ui
    val t = ui.telemetry
    val gaming = ui.game != null
    val calm = pcCalm(t, gaming)
    val hot = t != null && (t.cpu >= 85 || (t.gpuTemp ?: 0) >= 80)
    val color = when {
        t == null -> p.gray
        calm -> p.green
        hot -> p.red
        else -> p.orange
    }
    val numbers = t?.let { (if (gaming) "${it.gpuUtil ?: it.cpu} %" else "${it.cpu} %") + (it.gpuTemp?.let { g -> " · $g°" } ?: "") } ?: "sin datos"
    Row(
        modifier.panel(b, p, 22.dp).tap(scaleTo = 0.96f, onClick = x.onMesa).padding(horizontal = 12.dp)
            .semantics { contentDescription = "El PC: $numbers" }.testTag("pc"),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box {
            AppIcon("chip", null, color, 40.dp)
            val notes = ui.pcNotes.size
            if (notes > 0) {
                Badge(
                    notes, p,
                    Modifier.align(Alignment.TopEnd).offset(7.dp, (-6).dp).clickable(onClick = x.onOpenNotes)
                        .semantics { contentDescription = "Avisos del PC: $notes" },
                )
            }
        }
        Spacer(Modifier.width(11.dp))
        Column {
            Text(if (t == null) "PC" else if (calm) "PC bien" else "PC atento", maxLines = 1, style = T3.text(15.sp, p.label, FontWeight.SemiBold))
            Text(numbers, maxLines = 1, style = T3.text(13.sp, if (calm || t == null) p.label2 else color, FontWeight.Medium))
        }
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
    Box(modifier.panel(b, p, 26.dp).testTag("ahora")) {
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
        Modifier.size(size).shadow(8.dp, Squircle(14.dp), clip = false).clip(Squircle(14.dp))
            .background(Brush.linearGradient(listOf(accent.lighter(0.3f), accent))),
        contentAlignment = Alignment.Center,
    ) {
        if (art != null) Image(art, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop) else Icon2(glyph, Color.White, size * 0.42f)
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
            Text((if (media.playing) "Sonando · " else "En pausa · ") + media.app, maxLines = 1, style = T3.text(12.sp, p.label2, FontWeight.SemiBold))
            Text(media.title, maxLines = 1, style = T3.text(17.sp, p.label, FontWeight.SemiBold))
            Text(media.artist, maxLines = 1, style = T3.text(14.sp, p.label2))
            Spacer(Modifier.height(7.dp))
            Progress(frac, p.label.copy(alpha = 0.85f), p.label.copy(alpha = 0.14f), Modifier.fillMaxWidth())
            Row(Modifier.fillMaxWidth().padding(top = 3.dp)) {
                Text(clockTime(pos), maxLines = 1, style = T3.text(11.sp, p.label2, FontWeight.Medium))
                Spacer(Modifier.weight(1f))
                Text("-" + clockTime((media.duration - pos).coerceAtLeast(0.0)), maxLines = 1, style = T3.text(11.sp, p.label2, FontWeight.Medium))
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Glyph("prev", p.label, 22.dp, "Anterior") { x.a.mediaControl("previous") }
            Box(
                Modifier.size(46.dp).clip(CircleShape).background(p.label).tap { x.a.mediaControl("play_pause") }
                    .semantics { contentDescription = if (media.playing) "Pausar" else "Reproducir" },
                contentAlignment = Alignment.Center,
            ) { Icon2(if (media.playing) "pause" else "play-solid", if (p.night) Color.Black else Color.White, 20.dp) }
            Glyph("next", p.label, 22.dp, "Siguiente") { x.a.mediaControl("next") }
        }
    }
}

/** Un dibujo que se puede tocar (con un área de toque más grande que él). */
@Composable
private fun Glyph(icon: String, color: Color, size: Dp, description: String, onClick: () -> Unit) {
    Box(Modifier.size(40.dp).tap(scaleTo = 0.85f, onClick = onClick).semantics { contentDescription = description }, contentAlignment = Alignment.Center) {
        Icon2(icon, color, size)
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
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(7.dp).background(p.red, CircleShape))
                Spacer(Modifier.width(6.dp))
                Text("Jugando · " + game.source, maxLines = 1, style = T3.text(12.sp, p.label2, FontWeight.SemiBold))
            }
            Text(game.name, maxLines = 1, style = T3.text(17.sp, p.label, FontWeight.SemiBold))
            Spacer(Modifier.height(8.dp))
            Row(Modifier.fillMaxWidth()) {
                Text("Gráfica", maxLines = 1, style = T3.text(12.sp, p.label2))
                Spacer(Modifier.weight(1f))
                val gpu = t?.gpuUtil?.let { "$it %" } ?: "—"
                Text(gpu + (t?.gpuTemp?.let { " · $it°" } ?: ""), maxLines = 1, style = T3.text(12.sp, p.label, FontWeight.SemiBold))
            }
            Spacer(Modifier.height(4.dp))
            Progress((t?.gpuUtil ?: 0) / 100f, m.gameAccent, p.label.copy(alpha = 0.14f), Modifier.fillMaxWidth())
        }
        Column(horizontalAlignment = Alignment.End) {
            if (match != null && match.score.isNotEmpty()) {
                Text(match.score, maxLines = 1, style = T3.title(28.sp, p.label, FontWeight.SemiBold))
                Text(match.title, maxLines = 1, style = T3.text(12.sp, p.label2))
            } else {
                Text(sessionClock(seconds), maxLines = 1, style = T3.title(28.sp, p.label, FontWeight.SemiBold))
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
    Row(Modifier.fillMaxSize().padding(start = 16.dp, end = 14.dp, top = 12.dp, bottom = 12.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        Column(Modifier.weight(1f).fillMaxHeight()) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                TimerGlyph(p.orange, 14.dp)
                Spacer(Modifier.width(5.dp))
                Text("Próximo aviso", maxLines = 1, style = T3.text(13.sp, p.orange, FontWeight.SemiBold))
            }
            Spacer(Modifier.weight(1f))
            when {
                next != null || local != null -> {
                    Text(
                        countdownText(if (next != null) next.dueIn - x.elapsed else local ?: 0), maxLines = 1,
                        style = T3.title(36.sp, p.label, FontWeight.SemiBold),
                    )
                    Text(if (next == null || next.kind == "timer") "Temporizador" else next.text, maxLines = 1, style = T3.text(14.sp, p.label2))
                }
                m.ui.link != LinkStatus.OPEN -> {
                    Text("Sin conexión", maxLines = 1, style = T3.title(24.sp, p.label))
                    Text("Los avisos vuelven con el PC", maxLines = 1, style = T3.text(14.sp, p.label2))
                }
                else -> {
                    Text("Todo tranquilo", maxLines = 1, style = T3.title(24.sp, p.label))
                    Text("Sin avisos pendientes", maxLines = 1, style = T3.text(14.sp, p.label2))
                }
            }
        }
        if (list.size > 1) {
            // Lo que viene después, una línea cada uno (como en Recordatorios).
            Column(Modifier.weight(0.9f).fillMaxHeight(), verticalArrangement = Arrangement.Center) {
                list.drop(1).take(2).forEachIndexed { i, u ->
                    if (i > 0) Box(Modifier.fillMaxWidth().height(1.dp).background(p.separator))
                    Row(Modifier.padding(vertical = 9.dp), verticalAlignment = Alignment.CenterVertically) {
                        Box(Modifier.size(8.dp).background(if (u.kind == "timer") p.orange else p.blue, CircleShape))
                        Spacer(Modifier.width(8.dp))
                        Text(if (u.kind == "timer") "Temporizador" else u.text, maxLines = 1, style = T3.text(14.sp, p.label), modifier = Modifier.weight(1f))
                        Spacer(Modifier.width(8.dp))
                        Text(countdownText(u.dueIn - x.elapsed), maxLines = 1, style = T3.text(14.sp, p.label2, FontWeight.SemiBold))
                    }
                }
            }
        }
    }
}

/** El dibujo de un temporizador: un círculo con su aguja y el botón de arriba. */
@Composable
private fun TimerGlyph(color: Color, size: Dp) {
    Canvas(Modifier.size(size)) {
        val w = this.size.width
        val st = Stroke(w * 0.12f, cap = StrokeCap.Round)
        val c = Offset(w / 2, w * 0.56f)
        drawCircle(color, w * 0.4f, c, style = st)
        drawLine(color, c, Offset(c.x, c.y - w * 0.22f), st.width, StrokeCap.Round)
        drawLine(color, Offset(w * 0.38f, w * 0.06f), Offset(w * 0.62f, w * 0.06f), st.width, StrokeCap.Round)
    }
}

// ───────────────────────── fichas ─────────────────────────

private fun Ios.fichaColor(f: Ficha): Color = when (f) {
    Ficha.MOODLE -> blue
    Ficha.GASTOS -> green
    Ficha.ESTUDIO -> indigo
    Ficha.GYM -> orange
    Ficha.PC -> teal
}

/** Las fichas elegidas, como widgets pequeños: su icono dentro de un anillo (cuánto falta o cuánto llevas) y su valor. */
@Composable
private fun FichasRow3(x: LayoutArgs, b: Backdrop, p: Ios, modifier: Modifier) {
    val pal = palFor(x.m.clock)
    Row(modifier.testTag("fichas"), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        HomeTiles.list.forEach { f ->
            val l = lookOf(f, x, pal)
            val color = p.fichaColor(f)
            Column(
                Modifier.weight(1f).fillMaxHeight().panel(b, p, 20.dp).tap(scaleTo = 0.95f, onClick = l.onOpen)
                    .padding(start = 9.dp, end = 8.dp, top = 6.dp, bottom = 5.dp)
                    .semantics { contentDescription = "${l.name}: ${l.value}" }.testTag("ficha-${f.key}"),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Ring(l.meter, color, p) { Icon2(l.icon, Color.White, 10.dp) }
                    Spacer(Modifier.width(6.dp))
                    Text(l.name, maxLines = 1, style = T3.text(12.sp, p.label2, FontWeight.SemiBold))
                }
                Spacer(Modifier.weight(1f))
                Row(verticalAlignment = Alignment.Bottom) {
                    Text(l.value, maxLines = 1, style = T3.text(15.sp, p.label, FontWeight.SemiBold))
                    if (l.sub.isNotEmpty()) {
                        Spacer(Modifier.width(5.dp))
                        Text(l.sub, maxLines = 1, style = T3.text(11.sp, if (l.alert) p.red else p.label2), modifier = Modifier.padding(bottom = 1.dp))
                    }
                }
            }
        }
    }
}

/** Un círculo de color con su dibujo, rodeado de un anillo que se llena (como los anillos de actividad). */
@Composable
private fun Ring(f: Float, color: Color, p: Ios, content: @Composable () -> Unit) {
    val fill by animateFloatAsState(f.coerceIn(0f, 1f), Springs.smooth(), label = "anillo")
    Box(
        Modifier.size(22.dp).drawBehind {
            val w = 2.2.dp.toPx()
            val inset = w / 2
            val arc = Size(size.width - w, size.height - w)
            drawArc(color.copy(alpha = if (p.night) 0.28f else 0.22f), 0f, 360f, false, Offset(inset, inset), arc, style = Stroke(w))
            if (fill > 0f) drawArc(color, -90f, 360f * fill.coerceAtLeast(0.04f), false, Offset(inset, inset), arc, style = Stroke(w, cap = StrokeCap.Round))
        },
        contentAlignment = Alignment.Center,
    ) {
        Box(Modifier.size(15.dp).background(color, CircleShape), contentAlignment = Alignment.Center) { content() }
    }
}

// ───────────────────────── dock ─────────────────────────

/** El dock: los botones rápidos como iconos de app con su nombre debajo, la Mesa y los Ajustes. */
@Composable
private fun Dock3(x: LayoutArgs, b: Backdrop, p: Ios, modifier: Modifier) {
    val m = x.m
    val ui = m.ui
    Row(
        modifier.panel(b, p, 28.dp).padding(horizontal = 6.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceEvenly,
    ) {
        ui.actions.filter { it.quick }.take(6).forEach { a ->
            val s = keyState(a, ui.media)
            DockIcon(
                p, s.label, a.icon, m.icons[a.id], p.tone(a.color), live = s.live, enabled = x.canAct,
                confirming = ui.pending?.id == a.id, secondsLeft = x.secondsLeft, onClick = { x.press(a.id) },
            )
        }
        DockIcon(p, "Mesa", "sliders", null, p.indigo, live = false, enabled = true, confirming = false, secondsLeft = 0, onClick = x.onMesa, tag = "dock-mesa")
        DockIcon(p, "Ajustes", "gear", null, p.gray, live = false, enabled = true, confirming = false, secondsLeft = 0, onClick = x.onMore, tag = "dock-mas")
    }
}

@Composable
private fun DockIcon(
    p: Ios, label: String, icon: String, bitmap: ImageBitmap?, color: Color, live: Boolean, enabled: Boolean,
    confirming: Boolean, secondsLeft: Int, onClick: () -> Unit, tag: String? = null,
) {
    val pressed = remember { mutableStateOf(false) }
    val s by animateFloatAsState(if (pressed.value) 0.86f else 1f, Springs.snappy(), label = "icono")
    Column(
        Modifier.width(80.dp).graphicsLayer { alpha = if (enabled || confirming) 1f else 0.4f }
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
                    Modifier.size(46.dp).clip(Squircle(46.dp * 0.225f)).background(Brush.verticalGradient(listOf(p.red.lighter(), p.red))),
                    contentAlignment = Alignment.Center,
                ) { Text("$secondsLeft", maxLines = 1, style = T3.title(22.sp, Color.White)) }
            } else {
                AppIcon(icon, bitmap, color, 46.dp)
            }
            // Al pulsar, el icono se oscurece un poco (como en iOS).
            if (pressed.value) Box(Modifier.size(46.dp).clip(Squircle(46.dp * 0.225f)).background(Color.Black.copy(alpha = 0.2f)))
        }
        Spacer(Modifier.height(4.dp))
        Text(
            if (confirming) "¿Seguro?" else label, maxLines = 1,
            style = T3.text(11.sp, if (confirming) p.red else p.label, if (confirming) FontWeight.Bold else FontWeight.Medium),
        )
        // El punto de «está en marcha» (la música sonando, grabando…), como en el dock del Mac.
        Box(Modifier.padding(top = 2.dp).size(4.dp).background(if (live) p.label2 else Color.Transparent, CircleShape))
    }
}
