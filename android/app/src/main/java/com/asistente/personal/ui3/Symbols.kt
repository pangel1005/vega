package com.asistente.personal.ui3

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.Dp
import com.asistente.personal.ui2.icon2

/*
 * Los símbolos del aspecto «Cristal»: rellenos, con las puntas redondeadas y el mismo grosor de trazo, en el estilo de los
 * de iOS (dibujados aquí a mano sobre una rejilla de 24; no son los de Apple, que solo se pueden usar en sus aparatos).
 * Los nombres son los mismos que usan los botones del PC; lo que no está aquí se dibuja con los iconos de siempre.
 */

@Composable
internal fun Symbol(name: String, color: Color, size: Dp, modifier: Modifier = Modifier) {
    Canvas(modifier.size(size)) { symbol(name, color) }
}

private class Grid(val d: DrawScope, val c: Color) {
    val u = d.size.minDimension / 24f
    fun o(x: Float, y: Float) = Offset(x * u, y * u)
    val line = 2.3f

    /** Relleno con las esquinas suavizadas (un trazo redondo del mismo color alrededor). */
    fun fill(p: Path, soft: Float = 1.3f) {
        d.drawPath(p, c)
        d.drawPath(p, c, style = Stroke(soft * u, join = StrokeJoin.Round))
    }

    fun stroke(p: Path, w: Float = line) = d.drawPath(p, c, style = Stroke(w * u, cap = StrokeCap.Round, join = StrokeJoin.Round))
    fun seg(x1: Float, y1: Float, x2: Float, y2: Float, w: Float = line) = d.drawLine(c, o(x1, y1), o(x2, y2), w * u, StrokeCap.Round)
    fun dot(x: Float, y: Float, r: Float) = d.drawCircle(c, r * u, o(x, y))
    fun ring(x: Float, y: Float, r: Float, w: Float = line) = d.drawCircle(c, r * u, o(x, y), style = Stroke(w * u))
    fun rr(l: Float, t: Float, r: Float, b: Float, rad: Float) = d.drawRoundRect(c, o(l, t), Size((r - l) * u, (b - t) * u), CornerRadius(rad * u))

    fun poly(vararg xy: Float) = Path().apply {
        moveTo(xy[0] * u, xy[1] * u)
        var i = 2
        while (i < xy.size) {
            lineTo(xy[i] * u, xy[i + 1] * u)
            i += 2
        }
        close()
    }

    fun roundRect(l: Float, t: Float, r: Float, b: Float, rad: Float) = Path().apply {
        addRoundRect(RoundRect(l * u, t * u, r * u, b * u, CornerRadius(rad * u)))
    }

    fun circle(x: Float, y: Float, r: Float) = Path().apply { addOval(Rect(o(x, y), r * u)) }
    fun minus(a: Path, b: Path) = Path().apply { op(a, b, PathOperation.Difference) }
    fun arc(x: Float, y: Float, r: Float, start: Float, sweep: Float, w: Float = line) = d.drawArc(
        c, start, sweep, false, o(x - r, y - r), Size(2 * r * u, 2 * r * u), style = Stroke(w * u, cap = StrokeCap.Round),
    )

    /** El altavoz (relleno). */
    fun speaker() = fill(poly(3f, 9f, 7f, 9f, 12f, 4.8f, 12f, 19.2f, 7f, 15f, 3f, 15f))
}

internal fun DrawScope.symbol(name: String, c: Color) {
    val g = Grid(this, c)
    with(g) {
        when (name) {
            "power" -> {
                arc(12f, 13f, 7.6f, -55f, 290f)
                seg(12f, 3f, 12f, 11f)
            }
            "restart" -> {
                arc(12f, 12.5f, 7.6f, -40f, 310f)
                fill(poly(15.2f, 2.6f, 20.6f, 5.2f, 15.6f, 8.6f))
            }
            "sleep" -> fill(minus(circle(12f, 12f, 8.6f), circle(16.8f, 7.6f, 7.2f)))
            "lock" -> {
                stroke(Path().apply {
                    moveTo(o(8f, 11f).x, o(8f, 11f).y)
                    lineTo(o(8f, 8f).x, o(8f, 8f).y)
                    arcTo(Rect(o(8f, 4f), o(16f, 12f)), 180f, 180f, false)
                    lineTo(o(16f, 11f).x, o(16f, 11f).y)
                }, 2.2f)
                rr(5f, 10.5f, 19f, 21f, 2.6f)
            }
            "record" -> {
                ring(12f, 12f, 9f, 2f)
                dot(12f, 12f, 5.4f)
            }
            "screenshot" -> {
                for ((x, y, sx, sy) in listOf(floatArrayOf(3f, 3f, 1f, 1f), floatArrayOf(21f, 3f, -1f, 1f), floatArrayOf(3f, 21f, 1f, -1f), floatArrayOf(21f, 21f, -1f, -1f))) {
                    stroke(Path().apply {
                        moveTo((x) * u, (y + 5f * sy) * u)
                        lineTo(x * u, y * u)
                        lineTo((x + 5f * sx) * u, y * u)
                    }, 2.1f)
                }
                dot(12f, 12f, 3.6f)
            }
            "mute" -> {
                speaker()
                seg(15.5f, 9.5f, 20.5f, 14.5f, 2.1f)
                seg(20.5f, 9.5f, 15.5f, 14.5f, 2.1f)
            }
            "volume-up" -> {
                speaker()
                arc(12f, 12f, 4f, -50f, 100f, 2f)
                arc(12f, 12f, 7.8f, -50f, 100f, 2f)
            }
            "volume-down" -> {
                speaker()
                arc(12f, 12f, 4.2f, -50f, 100f, 2f)
            }
            "play" -> {
                fill(poly(3.5f, 6f, 3.5f, 18f, 12f, 12f))
                rr(14f, 6f, 16.6f, 18f, 1.1f)
                rr(18.8f, 6f, 21.4f, 18f, 1.1f)
            }
            "play-solid" -> fill(poly(7.5f, 4.6f, 7.5f, 19.4f, 19.8f, 12f), 2f)
            "pause" -> {
                rr(5.6f, 4.5f, 10f, 19.5f, 1.6f)
                rr(14f, 4.5f, 18.4f, 19.5f, 1.6f)
            }
            "prev" -> {
                fill(poly(12f, 6.5f, 12f, 17.5f, 3.2f, 12f))
                fill(poly(20.8f, 6.5f, 20.8f, 17.5f, 12f, 12f))
            }
            "next" -> {
                fill(poly(3.2f, 6.5f, 3.2f, 17.5f, 12f, 12f))
                fill(poly(12f, 6.5f, 12f, 17.5f, 20.8f, 12f))
            }
            "mic" -> {
                rr(8.6f, 2.4f, 15.4f, 14.6f, 3.4f)
                arc(12f, 11f, 6.4f, 0f, 180f, 1.9f)
                seg(12f, 17.4f, 12f, 21f, 1.9f)
                seg(8.6f, 21f, 15.4f, 21f, 1.9f)
            }
            "camera" -> {
                rr(1.8f, 6.4f, 15.4f, 17.6f, 3.2f)
                fill(poly(16.6f, 10.4f, 22f, 7f, 22f, 17f, 16.6f, 13.6f))
            }
            "gear" -> {
                val teeth = Path()
                for (i in 0 until 8) {
                    val tooth = roundRect(10.2f, 1.6f, 13.8f, 6.5f, 1.2f)
                    val m = androidx.compose.ui.graphics.Matrix().apply {
                        translate(12f * u, 12f * u)
                        rotateZ(i * 45f)
                        translate(-12f * u, -12f * u)
                    }
                    tooth.transform(m)
                    teeth.addPath(tooth)
                }
                val body = Path().apply { op(teeth, circle(12f, 12f, 8f), PathOperation.Union) }
                fill(minus(body, circle(12f, 12f, 3.4f)), 0.6f)
            }
            "sliders" -> {
                seg(3f, 6f, 21f, 6f, 1.9f)
                seg(3f, 12f, 21f, 12f, 1.9f)
                seg(3f, 18f, 21f, 18f, 1.9f)
                dot(15.5f, 6f, 2.8f)
                dot(8f, 12f, 2.8f)
                dot(13f, 18f, 2.8f)
            }
            "chip" -> {
                fill(minus(roundRect(5.5f, 5.5f, 18.5f, 18.5f, 2.6f), roundRect(9f, 9f, 15f, 15f, 1f)), 0.6f)
                for (k in listOf(9f, 12f, 15f)) {
                    seg(k, 2.2f, k, 4.4f, 1.6f)
                    seg(k, 19.6f, k, 21.8f, 1.6f)
                    seg(2.2f, k, 4.4f, k, 1.6f)
                    seg(19.6f, k, 21.8f, k, 1.6f)
                }
            }
            "cap" -> {
                fill(poly(12f, 4f, 23f, 9.4f, 12f, 14.8f, 1f, 9.4f))
                fill(Path().apply {
                    moveTo(6f * u, 12.4f * u)
                    lineTo(12f * u, 15.4f * u)
                    lineTo(18f * u, 12.4f * u)
                    lineTo(18f * u, 16.4f * u)
                    cubicTo(18f * u, 18.6f * u, 15.4f * u, 20.2f * u, 12f * u, 20.2f * u)
                    cubicTo(8.6f * u, 20.2f * u, 6f * u, 18.6f * u, 6f * u, 16.4f * u)
                    close()
                })
                seg(21.2f, 10.2f, 21.2f, 16f, 1.6f)
            }
            "wallet" -> {
                val card = minus(roundRect(2f, 5f, 22f, 19f, 3f), roundRect(-1f, 8.4f, 25f, 11f, 0f))
                fill(minus(card, roundRect(5f, 14f, 10f, 16f, 1f)), 0.6f)
            }
            "book" -> {
                fill(poly(2.5f, 5.2f, 10.8f, 6.6f, 10.8f, 20f, 2.5f, 18.4f))
                fill(poly(13.2f, 6.6f, 21.5f, 5.2f, 21.5f, 18.4f, 13.2f, 20f))
            }
            "flame" -> fill(Path().apply {
                moveTo(12f * u, 2.4f * u)
                cubicTo(16.8f * u, 6.8f * u, 19.6f * u, 10.6f * u, 19.6f * u, 14.6f * u)
                cubicTo(19.6f * u, 18.8f * u, 16.2f * u, 21.6f * u, 12f * u, 21.6f * u)
                cubicTo(7.8f * u, 21.6f * u, 4.4f * u, 18.8f * u, 4.4f * u, 14.8f * u)
                cubicTo(4.4f * u, 11.8f * u, 6.2f * u, 9.6f * u, 8.2f * u, 8f * u)
                cubicTo(8.2f * u, 10.4f * u, 9.2f * u, 12f * u, 10.6f * u, 12.6f * u)
                cubicTo(10.2f * u, 8.6f * u, 10.8f * u, 5.2f * u, 12f * u, 2.4f * u)
                close()
            })
            "check" -> stroke(Path().apply {
                moveTo(5f * u, 12.6f * u)
                lineTo(10f * u, 17.6f * u)
                lineTo(19.4f * u, 6.6f * u)
            }, 2.7f)
            "note" -> {
                dot(8.4f, 17.6f, 3.4f)
                rr(10.4f, 4.6f, 12.4f, 17.6f, 1f)
                fill(poly(10.4f, 4.6f, 19.4f, 2.6f, 19.4f, 6.8f, 12.4f, 8.6f))
            }
            "pad" -> {
                val body = Path().apply {
                    moveTo(7f * u, 6.5f * u)
                    lineTo(17f * u, 6.5f * u)
                    cubicTo(20.5f * u, 6.5f * u, 22.6f * u, 10f * u, 22.8f * u, 15f * u)
                    cubicTo(23f * u, 18.2f * u, 20.4f * u, 19.6f * u, 18.4f * u, 17.4f * u)
                    lineTo(16.2f * u, 15f * u)
                    lineTo(7.8f * u, 15f * u)
                    lineTo(5.6f * u, 17.4f * u)
                    cubicTo(3.6f * u, 19.6f * u, 1f * u, 18.2f * u, 1.2f * u, 15f * u)
                    cubicTo(1.4f * u, 10f * u, 3.5f * u, 6.5f * u, 7f * u, 6.5f * u)
                    close()
                }
                var cut = minus(body, roundRect(6.2f, 8.2f, 7.8f, 13.2f, 0.6f))
                cut = minus(cut, roundRect(4.5f, 9.9f, 9.5f, 11.5f, 0.6f))
                cut = minus(cut, circle(16.4f, 9.6f, 1.2f))
                cut = minus(cut, circle(18.6f, 12f, 1.2f))
                fill(cut, 0.8f)
            }
            "app" -> {
                rr(3.5f, 3.5f, 10.8f, 10.8f, 2.4f)
                rr(13.2f, 3.5f, 20.5f, 10.8f, 2.4f)
                rr(3.5f, 13.2f, 10.8f, 20.5f, 2.4f)
                rr(13.2f, 13.2f, 20.5f, 20.5f, 2.4f)
            }
            "more" -> {
                dot(5f, 12f, 2.2f)
                dot(12f, 12f, 2.2f)
                dot(19f, 12f, 2.2f)
            }
            "cancel" -> {
                seg(6f, 6f, 18f, 18f, 2.6f)
                seg(18f, 6f, 6f, 18f, 2.6f)
            }
            "stop" -> rr(5f, 5f, 19f, 19f, 3.2f)
            "timer" -> {
                ring(12f, 13.4f, 8f, 2.1f)
                seg(12f, 13.4f, 12f, 9f, 2.1f)
                seg(9.4f, 2.6f, 14.6f, 2.6f, 2.1f)
            }
            "bell" -> {
                fill(Path().apply {
                    moveTo(12f * u, 3f * u)
                    cubicTo(8.2f * u, 3f * u, 6f * u, 5.8f * u, 6f * u, 9.4f * u)
                    lineTo(6f * u, 13.8f * u)
                    lineTo(3.8f * u, 17f * u)
                    lineTo(20.2f * u, 17f * u)
                    lineTo(18f * u, 13.8f * u)
                    lineTo(18f * u, 9.4f * u)
                    cubicTo(18f * u, 5.8f * u, 15.8f * u, 3f * u, 12f * u, 3f * u)
                    close()
                })
                dot(12f, 19.6f, 2.2f)
            }
            "thermo" -> {
                stroke(Path().apply {
                    moveTo(9.4f * u, 14f * u)
                    lineTo(9.4f * u, 5.2f * u)
                    arcTo(Rect(o(9.4f, 2.6f), o(14.6f, 7.8f)), 180f, 180f, false)
                    lineTo(14.6f * u, 14f * u)
                }, 1.9f)
                dot(12f, 17.2f, 4.4f)
                seg(12f, 8f, 12f, 16f, 2.2f)
            }
            "memory" -> {
                fill(minus(roundRect(2.5f, 6f, 21.5f, 16f, 2f), roundRect(10.6f, 13.4f, 13.4f, 17f, 0.6f)), 0.6f)
                for (k in listOf(5f, 8f, 16f, 19f)) seg(k, 17.6f, k, 20f, 1.6f)
            }
            "vega" -> {
                rr(6.6f, 6.2f, 10.4f, 15.6f, 1.9f)
                rr(13.6f, 6.2f, 17.4f, 15.6f, 1.9f)
            }
            else -> icon2(name, c)
        }
    }
}
