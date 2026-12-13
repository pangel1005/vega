package com.asistente.personal.ui3

import android.os.Build
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlurEffect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.TileMode
import androidx.compose.ui.graphics.addOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.layer.drawLayer
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/*
 * El cristal del aspecto «Cristal»: paneles que dejan ver el fondo desenfocado, como los materiales de iOS.
 *
 * El fondo de pantalla (`glassSource`) se graba en una capa; una segunda capa lo dibuja desenfocado y con el color avivado
 * (lo que hace iOS para que el cristal no se vea gris). Cada panel (`glass`) pinta el trozo de esa capa que tiene detrás,
 * recortado a su forma, y encima un velo, un brillo arriba y un borde de luz. Hay un solo desenfoque para toda la pantalla,
 * por muchos paneles que haya, y el fondo no se mueve: la gráfica del teléfono lo calcula una vez y lo reutiliza.
 *
 * Sin Android 12 (desenfoque por hardware) el panel queda como un velo casi opaco: se ve bien, solo que sin transparencia.
 */

@Stable
internal class Backdrop(internal val sharp: GraphicsLayer, internal val soft: GraphicsLayer, internal val blur: Dp) {
    internal var origin by mutableStateOf(Offset.Zero)
    internal val canBlur = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
}

@Composable
internal fun rememberBackdrop(blur: Dp = 40.dp, saturation: Float = 1.4f): Backdrop {
    val sharp = rememberGraphicsLayer()
    val soft = rememberGraphicsLayer()
    return remember(sharp, soft, blur, saturation) {
        soft.colorFilter = ColorFilter.colorMatrix(ColorMatrix().apply { setToSaturation(saturation) })
        Backdrop(sharp, soft, blur)
    }
}

/** Lo que hay detrás del cristal (el fondo de pantalla): se dibuja normal y, además, se graba para los paneles. */
internal fun Modifier.glassSource(b: Backdrop): Modifier = this
    .onGloballyPositioned { b.origin = it.positionInRoot() }
    .drawWithContent {
        b.sharp.record { this@drawWithContent.drawContent() }
        if (b.canBlur) {
            val r = b.blur.toPx()
            b.soft.renderEffect = BlurEffect(r, r, TileMode.Clamp)
        }
        b.soft.record { drawLayer(b.sharp) }
        drawLayer(b.sharp)
    }

/**
 * Un panel de cristal. `tint` es el velo (blanco de día, gris oscuro de noche, con transparencia); `rim`, el borde de luz,
 * más fuerte arriba a la izquierda, como si la luz viniera de ahí; `sheen`, cuánto brilla la mitad de arriba.
 */
internal fun Modifier.glass(
    b: Backdrop, shape: Shape, tint: Color, rim: Color = Color.White.copy(alpha = 0.5f), rimWidth: Dp = 1.dp, sheen: Float = 0f,
): Modifier = composed {
    var at by remember { mutableStateOf(Offset.Zero) }
    onGloballyPositioned { at = it.positionInRoot() }.drawBehind {
        val path = Path().apply { addOutline(shape.createOutline(size, layoutDirection, this@drawBehind)) }
        if (b.canBlur) {
            clipPath(path) { translate(b.origin.x - at.x, b.origin.y - at.y) { drawLayer(b.soft) } }
            drawPath(path, tint)
        } else {
            drawPath(path, tint.copy(alpha = maxOf(tint.alpha, 0.92f)))
        }
        if (sheen > 0f) drawPath(path, Brush.verticalGradient(0f to Color.White.copy(alpha = sheen), 0.55f to Color.Transparent))
        if (rim.alpha > 0f) {
            // El trazo va centrado en el borde: recortado a la forma, solo se ve la mitad de dentro.
            clipPath(path) {
                drawPath(
                    path,
                    Brush.linearGradient(
                        0f to rim, 0.3f to rim.copy(alpha = rim.alpha * 0.12f), 0.7f to rim.copy(alpha = rim.alpha * 0.12f), 1f to rim.copy(alpha = rim.alpha * 0.75f),
                        start = Offset.Zero, end = Offset(size.width, size.height),
                    ),
                    style = Stroke(rimWidth.toPx() * 2),
                )
            }
        }
    }
}
