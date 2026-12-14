package com.asistente.personal.ui2

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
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
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.asistente.personal.ui.Text
import com.asistente.personal.ui.led.Mood

/*
 * Vega en pequeño, en la cabecera de cada pantalla (diseño «Vega viva»): su cara de siempre sobre una ficha del color de la
 * pantalla, con lo que se pone para esa cosa (cascos en la música, gafas en el estudio…). Parpadea y mira como la grande.
 */

/** Si Vega se viste según lo que pasa (se cambia en «Más» y se recuerda). */
internal object VegaDress {
    private var prefs: android.content.SharedPreferences? = null
    private var state by mutableStateOf(true)
    var on: Boolean
        get() = state
        set(v) {
            state = v
            prefs?.edit()?.putBoolean(KEY, v)?.apply()
        }

    fun load(p: android.content.SharedPreferences) {
        prefs = p
        state = p.getBoolean(KEY, true)
    }

    private const val KEY = "vega_se_viste"
}

@Composable
internal fun VegaBadge(outfit: Outfit, color: Color, modifier: Modifier = Modifier) {
    // Tinta oscura sobre casi todos los colores (se lee mejor en una ficha tan pequeña); crema solo sobre los muy oscuros.
    val ink = if (color.luminance() > 0.18f) Color(0xFF211D17) else Color(0xFFFDF8EE)
    Box(modifier.size(56.dp, 44.dp).clip(RoundedCornerShape(16.dp)).background(color).testTag("vega-badge")) {
        // La pompa ocupa la ficha entera; la cara dibujada (si no hay pompa) lleva su margen.
        Pompa(Mood.IDLE, false, color, Modifier.fillMaxSize()) {
            FaceDrawn(
                mood = Mood.IDLE, pulse = 0, pulseAmount = 0f, glance = null, ink = ink, night = false,
                hot = false, low = false, game = VegaDress.on && outfit == Outfit.HEADSET,
                modifier = Modifier.fillMaxSize().padding(start = 7.dp, end = 7.dp, top = 11.dp, bottom = 6.dp),
                outfit = if (VegaDress.on) outfit else Outfit.NONE,
            )
        }
    }
}

/** La ficha de Vega con una frase suya a la izquierda (si la hay). Ocupa el hueco que se le dé y se pega a la derecha. */
@Composable
internal fun VegaSays(outfit: Outfit, color: Color, line: String, p: Pal, modifier: Modifier = Modifier) {
    Row(modifier, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.End) {
        if (line.isNotEmpty()) {
            Text(
                line, maxLines = 1, style = Type2.body(13.sp, p.ink, line = 16.sp),
                modifier = Modifier.weight(1f, fill = false).clip(RoundedCornerShape(17.dp, 17.dp, 6.dp, 17.dp)).background(p.tile)
                    .padding(horizontal = 13.dp, vertical = 8.dp).testTag("vega-says"),
            )
            Spacer(Modifier.width(8.dp))
        }
        VegaBadge(outfit, color)
    }
}
