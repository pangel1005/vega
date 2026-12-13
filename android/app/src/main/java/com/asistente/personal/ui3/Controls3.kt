package com.asistente.personal.ui3

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.asistente.personal.ui.Text
import com.asistente.personal.ui2.Icon2

/*
 * Los controles del aspecto «Cristal», con la forma y el movimiento de los de iOS: iconos de app, interruptor, control
 * segmentado y filas de ajustes agrupadas.
 */

/** Al pulsar, el elemento se encoge un poco y vuelve con un muelle (como los botones de iOS). */
@Composable
internal fun Modifier.tap(enabled: Boolean = true, scaleTo: Float = 0.94f, onClick: () -> Unit): Modifier {
    val source = remember { MutableInteractionSource() }
    val pressed by source.collectIsPressedAsState()
    val s by animateFloatAsState(if (pressed) scaleTo else 1f, Springs.snappy(), label = "pulsar")
    return graphicsLayer {
        scaleX = s
        scaleY = s
    }.clickable(source, indication = null, enabled = enabled, onClick = onClick)
}

/**
 * Un icono de app: un cuadrado de esquinas continuas con un degradado leve de su color y el dibujo en blanco. Si el PC mandó
 * el icono de verdad (Spotify, Discord…), se usa ese.
 */
@Composable
internal fun AppIcon(icon: String, bitmap: ImageBitmap?, color: Color, size: Dp, modifier: Modifier = Modifier, glyph: Color = Color.White) {
    val shape = Squircle(size * 0.225f)
    Box(
        modifier.size(size).clip(shape).background(Brush.verticalGradient(listOf(color.lighter(), color))),
        contentAlignment = Alignment.Center,
    ) {
        when {
            bitmap != null -> Image(bitmap, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
            icon == "gear" -> Gear(glyph, size * 0.62f)
            icon == "vega" -> Canvas(Modifier.size(size)) {
                // Los ojos de Vega: dos cápsulas.
                val w = this.size.width
                val ew = w * 0.17f
                val eh = w * 0.36f
                drawRoundRect(glyph, Offset(w * 0.27f, w * 0.27f), Size(ew, eh), androidx.compose.ui.geometry.CornerRadius(ew / 2))
                drawRoundRect(glyph, Offset(w * 0.56f, w * 0.27f), Size(ew, eh), androidx.compose.ui.geometry.CornerRadius(ew / 2))
            }
            else -> Icon2(icon, glyph, size * 0.5f)
        }
    }
}

/** La rueda dentada de «Ajustes». */
@Composable
internal fun Gear(color: Color, size: Dp, modifier: Modifier = Modifier) {
    Canvas(modifier.size(size)) {
        val c = center
        val r = this.size.minDimension / 2f
        repeat(10) { i ->
            rotate(i * 36f, c) {
                drawRoundRect(color, Offset(c.x - r * 0.12f, c.y - r), Size(r * 0.24f, r * 0.4f), androidx.compose.ui.geometry.CornerRadius(r * 0.06f))
            }
        }
        drawCircle(color, r * 0.72f, c)
        drawCircle(Color(0x66000000), r * 0.3f, c, style = Stroke(r * 0.12f))
        drawCircle(color.copy(alpha = 0.55f), r * 0.24f, c)
    }
}

/** El interruptor de iOS: pista verde cuando está encendido; la bola se desliza con un muelle. */
@Composable
internal fun IosSwitch(checked: Boolean, onChange: (Boolean) -> Unit, p: Ios, modifier: Modifier = Modifier, label: String = "") {
    val track by animateColorAsState(if (checked) p.green else p.fill, Springs.smooth(), label = "pista")
    val x by animateDpAsState(if (checked) 18.dp else 0.dp, Springs.bouncy(), label = "bola")
    Box(
        modifier.size(46.dp, 28.dp).clip(RoundedCornerShape(50)).background(track)
            .clickable(remember { MutableInteractionSource() }, indication = null) { onChange(!checked) }
            .semantics {
                role = Role.Switch
                contentDescription = label
                stateDescription = if (checked) "Activado" else "Desactivado"
            },
    ) {
        Box(Modifier.padding(2.dp).offset(x = x).size(24.dp).shadow(3.dp, CircleShape).background(Color.White, CircleShape))
    }
}

/** El control segmentado de iOS: una pista gris y una pastilla que se desliza bajo la opción elegida. */
@Composable
internal fun IosSegmented(options: List<String>, selected: Int, p: Ios, onSelect: (Int) -> Unit, modifier: Modifier = Modifier) {
    BoxWithConstraints(modifier.height(32.dp).clip(RoundedCornerShape(9.dp)).background(p.fill).padding(2.dp)) {
        val w = maxWidth / options.size
        val x by animateDpAsState(w * selected.coerceIn(0, options.size - 1), Springs.snappy(), label = "segmento")
        Box(
            Modifier.offset(x = x).width(w).fillMaxHeight()
                .shadow(if (p.night) 0.dp else 2.dp, RoundedCornerShape(7.dp)).background(p.thumb, RoundedCornerShape(7.dp)),
        )
        Row(Modifier.fillMaxSize()) {
            options.forEachIndexed { i, o ->
                Box(
                    Modifier.weight(1f).fillMaxHeight()
                        .clickable(remember { MutableInteractionSource() }, indication = null) { onSelect(i) }
                        .semantics { role = Role.Tab },
                    contentAlignment = Alignment.Center,
                ) {
                    Text(o, maxLines = 1, style = T3.text(13.sp, p.label, if (i == selected) FontWeight.SemiBold else FontWeight.Medium))
                }
            }
        }
    }
}

/** Una sección de una lista agrupada (como en Ajustes de iOS): título en versalitas y una tarjeta con las filas. */
@Composable
internal fun Group(p: Ios, title: String?, modifier: Modifier = Modifier, footer: String? = null, content: @Composable ColumnScope.() -> Unit) {
    Column(modifier) {
        if (title != null) Text(title.uppercase(), maxLines = 1, style = T3.caps(p.label2), modifier = Modifier.padding(start = 14.dp, bottom = 5.dp))
        Column(Modifier.fillMaxWidth().clip(Squircle(12.dp)).background(p.card), content = content)
        if (footer != null) Text(footer, style = T3.text(11.sp, p.label2, line = 14.sp), modifier = Modifier.padding(start = 14.dp, end = 10.dp, top = 5.dp))
    }
}

/**
 * Una fila de ajustes: su icono (un cuadradito de color), el nombre y, a la derecha, el valor con su flecha o un control.
 * `divider` dibuja la línea fina de debajo (empieza tras el icono, como en iOS).
 */
@Composable
internal fun SettingRow3(
    p: Ios, icon: String, color: Color, title: String, value: String? = null, chevron: Boolean = false, divider: Boolean = true,
    onClick: (() -> Unit)? = null, trailing: (@Composable () -> Unit)? = null,
) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = 44.dp)
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .drawBehind {
                if (divider) drawLine(p.separator, Offset(52.dp.toPx(), size.height - 0.5f), Offset(size.width, size.height - 0.5f), 1f)
            }
            .padding(start = 12.dp, end = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppIcon(icon, null, color, 28.dp)
        Spacer(Modifier.width(12.dp))
        Text(title, maxLines = 1, style = T3.text(15.sp, p.label), modifier = Modifier.weight(1f))
        if (value != null) Text(value, maxLines = 1, style = T3.text(15.sp, p.label2))
        if (chevron) {
            Spacer(Modifier.width(6.dp))
            Chevron(p.label3)
        }
        trailing?.invoke()
    }
}

/** La flecha fina de «entrar» de las listas de iOS. */
@Composable
internal fun Chevron(color: Color, modifier: Modifier = Modifier) {
    Canvas(modifier.size(8.dp, 13.dp)) {
        val s = Stroke(2.dp.toPx(), cap = StrokeCap.Round)
        drawLine(color, Offset(1.dp.toPx(), 1.dp.toPx()), Offset(size.width - 1.dp.toPx(), size.height / 2), s.width, StrokeCap.Round)
        drawLine(color, Offset(size.width - 1.dp.toPx(), size.height / 2), Offset(1.dp.toPx(), size.height - 1.dp.toPx()), s.width, StrokeCap.Round)
    }
}

/** La barra de progreso fina de iOS (la de la música, por ejemplo). */
@Composable
internal fun Progress(f: Float, color: Color, track: Color, modifier: Modifier = Modifier, h: Dp = 4.dp) {
    Box(modifier.height(h).clip(RoundedCornerShape(50)).background(track)) {
        Box(Modifier.fillMaxHeight().fillMaxWidth(f.coerceIn(0f, 1f)).background(color, RoundedCornerShape(50)))
    }
}

/** El círculo rojo con un número de los avisos sin leer. */
@Composable
internal fun Badge(count: Int, p: Ios, modifier: Modifier = Modifier) {
    Box(
        modifier.heightIn(min = 18.dp).clip(RoundedCornerShape(50)).background(p.red).padding(horizontal = 5.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(if (count > 99) "99+" else "$count", maxLines = 1, style = T3.text(11.sp, Color.White, FontWeight.Bold))
    }
}

/** Un botón redondo de cristal, como los del Centro de control: encendido se llena de su color. */
@Composable
internal fun RoundToggle(icon: String, on: Boolean, onColor: Color, p: Ios, size: Dp, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val bg by animateColorAsState(if (on) onColor else p.label.copy(alpha = if (p.night) 0.14f else 0.08f), Springs.smooth(), label = "botón")
    Box(modifier.size(size).clip(CircleShape).background(bg).tap(onClick = onClick), contentAlignment = Alignment.Center) {
        Icon2(icon, if (on) Color.White else p.label, size * 0.48f)
    }
}
