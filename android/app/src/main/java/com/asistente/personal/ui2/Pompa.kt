package com.asistente.personal.ui2

import android.content.Context
import android.graphics.RuntimeShader
import android.os.Build
import androidx.compose.foundation.layout.Spacer
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ShaderBrush
import androidx.compose.ui.platform.LocalContext
import com.asistente.personal.R
import com.asistente.personal.ui.led.Mood
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.sin

/*
 * La cara «Pompa» de Vega en las pantallas de Android (las que no son de Flutter): una pompa de jabón en 3D con la cara de
 * luz dentro. El sombreador es el mismo que el de Flutter (`vega_flutter/shaders/pompa.frag`), pasado a AGSL por
 * `scripts/pompa-agsl.py` (`res/raw/pompa.agsl`). Las expresiones y su animación son las de `vega_flutter/lib/pompa.dart`.
 *
 * Necesita Android 13 (sombreadores en tiempo de ejecución); antes, o si algo falla, se ve la cara de siempre.
 */

/** Las expresiones: ojos (alto, ancho, alegría, —) · mirada x, y, inclinación, aplastado · boca (curva, abierta, «o», ancho) ·
 * mofletes, —, energía, dormida · color. */
private object Expr {
    val reposo = floatArrayOf(.13f, .075f, 0f, 0f, 0f, 0f, 0f, 0f, .5f, 0f, 0f, .15f, 0f, 0f, .3f, 0f, .4f, .75f, 1f)
    val feliz = floatArrayOf(.1f, .085f, 1f, 0f, 0f, .02f, .07f, .05f, 1f, .28f, 0f, .2f, 1f, 0f, .8f, 0f, 1f, .78f, .3f)
    val escucho = floatArrayOf(.17f, .082f, 0f, 0f, 0f, .02f, -.13f, -.03f, .2f, 0f, .55f, .1f, 0f, 0f, .75f, 0f, 1f, .58f, .15f)
    val pensando = floatArrayOf(.1f, .075f, 0f, 0f, .07f, .08f, .1f, 0f, 0f, 0f, 0f, .07f, 0f, 0f, .6f, 0f, .72f, .45f, 1f)
    val hablando = floatArrayOf(.13f, .078f, 0f, 0f, 0f, 0f, .03f, 0f, .5f, .3f, 0f, .15f, 0f, 0f, .7f, 0f, .35f, .6f, 1f)
    val sorpresa = floatArrayOf(.2f, .1f, 0f, 0f, 0f, .03f, 0f, -.09f, 0f, 0f, 1f, .1f, 0f, 0f, 1f, 0f, 1f, .4f, .6f)
    val alerta = floatArrayOf(.19f, .095f, 0f, 0f, 0f, .02f, 0f, -.06f, -.2f, 0f, .6f, .1f, 0f, 0f, 1f, 0f, 1f, .27f, .23f)
    val triste = floatArrayOf(.1f, .07f, 0f, 0f, 0f, -.06f, -.06f, .04f, -.9f, 0f, 0f, .13f, 0f, 0f, .2f, 0f, .45f, .55f, .85f)
    val dormida = floatArrayOf(.012f, .09f, 0f, 0f, 0f, -.03f, .05f, .05f, .3f, 0f, 0f, .07f, 0f, 0f, .1f, 1f, .45f, .45f, .9f)

    fun of(mood: Mood, confirming: Boolean): FloatArray = if (confirming) alerta else when (mood) {
        Mood.LISTEN -> escucho
        Mood.THINK -> pensando
        Mood.TALK -> hablando
        Mood.HAPPY -> feliz
        Mood.SLEEP -> dormida
        Mood.ALERT -> sorpresa
        Mood.ERROR -> alerta
        Mood.OFFLINE -> triste
        Mood.IDLE -> reposo
    }
}

/** El texto del sombreador (se lee una vez) o null si este teléfono no puede. */
private object PompaSource {
    private var text: String? = null
    private var failed = false

    fun get(context: Context): String? {
        if (failed) return null
        text?.let { return it }
        return try {
            context.resources.openRawResource(R.raw.pompa).bufferedReader().use { it.readText() }.also { text = it }
        } catch (_: Throwable) {
            failed = true
            null
        }
    }

    /** En las pruebas (Robolectric) no hay gráfica de verdad: allí se ve la cara de siempre. */
    val supported: Boolean = Build.VERSION.SDK_INT >= 33 && Build.FINGERPRINT != "robolectric"
}

private var checked = false

/** Una vez al arrancar: compila el sombreador y dice en el registro si va (así se prueba sin tocar la pantalla). */
internal fun checkPompa(context: Context) {
    if (checked || !PompaSource.supported) return
    checked = true
    val src = PompaSource.get(context) ?: return android.util.Log.w("Pompa", "no se pudo leer el sombreador").let {}
    runCatching { RuntimeShader(src) }
        .onSuccess { android.util.Log.i("Pompa", "sombreador OK") }
        .onFailure { android.util.Log.w("Pompa", "el sombreador no compila: ${it.message}") }
}

/**
 * La Pompa, si se puede; si no, [fallback]. [background] es lo que hay detrás (o un tono medio suyo): se ve a través de la
 * pompa y, si es claro, la cara pasa a ser tinta oscura en vez de luz.
 */
@Composable
internal fun Pompa(mood: Mood, confirming: Boolean, background: Color, modifier: Modifier = Modifier, fallback: @Composable () -> Unit) {
    val context = LocalContext.current
    val shader = remember {
        if (!PompaSource.supported) null else PompaSource.get(context)?.let { src ->
            runCatching { RuntimeShader(src) }.onFailure { android.util.Log.w("Pompa", "el sombreador no compila: ${it.message}") }.getOrNull()
        }
    }
    if (shader == null) {
        fallback()
        return
    }
    val input = rememberUpdatedState(mood to confirming)
    val cur = remember { Expr.reposo.copyOf() }
    val out = remember { FloatArray(19) }
    val clock = remember { floatArrayOf(0f) }
    val tick = remember { mutableIntStateOf(0) }
    LaunchedEffect(Unit) {
        var last = 0L
        var lastPaint = 0L
        while (true) {
            withFrameNanos { now ->
                val dt = if (last == 0L) 0.016f else ((now - last) / 1e9f).coerceAtMost(0.1f)
                last = now
                clock[0] += dt
                val (m, c) = input.value
                val target = Expr.of(m, c)
                val k = min(1f, dt * 7f)
                for (i in cur.indices) cur[i] += (target[i] - cur[i]) * k
                // Como mucho 30 cuadros por segundo: de sobra para una cara y la mitad de trabajo para la gráfica.
                if (now - lastPaint >= 32_000_000L) {
                    lastPaint = now
                    animate(cur, out, clock[0], if (c) null else m)
                    tick.intValue++
                }
            }
        }
    }
    Spacer(
        modifier.drawBehind {
            tick.intValue // se vuelve a dibujar con cada cuadro nuevo (sin recomponer)
            shader.setFloatUniform("uSize", size.width, size.height)
            shader.setFloatUniform("uT", clock[0])
            shader.setFloatUniform("uE1", out[0], out[1], out[2], out[3])
            shader.setFloatUniform("uE2", out[4], out[5], out[6], out[7])
            shader.setFloatUniform("uM", out[8], out[9], out[10], out[11])
            shader.setFloatUniform("uX", out[12], out[13], out[14], out[15])
            shader.setFloatUniform("uC", out[16], out[17], out[18])
            shader.setFloatUniform("uBg", background.red, background.green, background.blue)
            drawRect(ShaderBrush(shader))
        },
    )
}

/** Lo que se mueve solo encima de la expresión: el bote, la respiración, la boca al hablar, la mirada al pensar… */
private fun animate(cur: FloatArray, out: FloatArray, t: Float, mood: Mood?) {
    cur.copyInto(out)
    out[13] = sin(t * 1.6f) * .03f * (1 + cur[14])
    out[7] += sin(t * 2.1f) * .012f
    when (mood) {
        Mood.HAPPY -> out[7] += abs(sin(t * 6f)) * .05f - .025f
        Mood.TALK -> out[9] = .12f + .32f * abs(sin(t * 9f) * sin(t * 3.7f + 1f))
        Mood.THINK -> {
            out[4] = .05f * cos(t * .9f) + .03f
            out[5] = .08f + .02f * sin(t * 1.3f)
        }
        Mood.LISTEN -> out[6] += sin(t * 2.4f) * .02f
        else -> {}
    }
}
