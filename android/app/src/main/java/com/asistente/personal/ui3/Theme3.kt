package com.asistente.personal.ui3

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.SpringSpec
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp
import com.asistente.personal.ui2.palFor

/*
 * Aspecto «Cristal» (inspirado en iOS): el lenguaje visual.
 *
 * - Colores: los de sistema de iOS (azul, verde, naranja…), con su versión clara y oscura, y textos en tres niveles
 *   (principal, secundario y terciario) como los de iOS.
 * - Formas: esquinas «continuas» (squircle): la curva entra poco a poco desde el lado recto, sin el codo de una esquina
 *   redonda normal. Es lo que hace que los iconos y las tarjetas de iOS se vean así.
 * - Movimiento: muelles (springs) en vez de animaciones por tiempo: todo sigue al dedo y se asienta con un rebote corto.
 * - Letra: Inter, la libre más parecida a la de Apple (SF Pro solo se puede usar en aparatos de Apple).
 */

internal class Ios(
    val night: Boolean,
    /** Texto principal, secundario y terciario. */
    val label: Color, val label2: Color, val label3: Color,
    val separator: Color,
    /** El fondo de los controles (interruptor apagado, control segmentado). */
    val fill: Color,
    /** El botón deslizante del control segmentado. */
    val thumb: Color,
    /** Las tarjetas de una lista agrupada y su fondo. */
    val card: Color, val grouped: Color,
    /** Los velos del cristal: normal y grueso (hojas). */
    val glass: Color, val glassThick: Color, val rim: Color,
    val blue: Color, val green: Color, val orange: Color, val red: Color, val yellow: Color,
    val purple: Color, val pink: Color, val teal: Color, val indigo: Color, val gray: Color,
)

internal val IosDay = Ios(
    night = false,
    label = Color(0xFF000000), label2 = Color(0xFF3C3C43).copy(alpha = 0.72f), label3 = Color(0xFF3C3C43).copy(alpha = 0.45f),
    separator = Color(0xFF3C3C43).copy(alpha = 0.2f),
    fill = Color(0xFF767680).copy(alpha = 0.16f), thumb = Color.White,
    card = Color.White, grouped = Color(0xFFF2F2F7),
    glass = Color.White.copy(alpha = 0.82f), glassThick = Color(0xFFF2F2F7).copy(alpha = 0.92f), rim = Color.White.copy(alpha = 0.9f),
    blue = Color(0xFF007AFF), green = Color(0xFF34C759), orange = Color(0xFFFF9500), red = Color(0xFFFF3B30), yellow = Color(0xFFFFCC00),
    purple = Color(0xFFAF52DE), pink = Color(0xFFFF2D55), teal = Color(0xFF30B0C7), indigo = Color(0xFF5856D6), gray = Color(0xFF8E8E93),
)

internal val IosNight = Ios(
    night = true,
    label = Color.White, label2 = Color(0xFFEBEBF5).copy(alpha = 0.68f), label3 = Color(0xFFEBEBF5).copy(alpha = 0.38f),
    separator = Color(0xFF545458).copy(alpha = 0.65f),
    fill = Color(0xFF767680).copy(alpha = 0.34f), thumb = Color(0xFF636366),
    card = Color(0xFF2C2C2E), grouped = Color(0xFF1C1C1E),
    glass = Color(0xFF1C1C1E).copy(alpha = 0.62f), glassThick = Color(0xFF1C1C1E).copy(alpha = 0.92f), rim = Color.White.copy(alpha = 0.3f),
    blue = Color(0xFF0A84FF), green = Color(0xFF30D158), orange = Color(0xFFFF9F0A), red = Color(0xFFFF453A), yellow = Color(0xFFFFD60A),
    purple = Color(0xFFBF5AF2), pink = Color(0xFFFF375F), teal = Color(0xFF40C8E0), indigo = Color(0xFF5E5CE6), gray = Color(0xFF8E8E93),
)

/** Claro u oscuro, con la misma regla que el resto de Vega (de 7 a 20 h, o lo elegido en «Tema»). */
internal fun iosFor(clock: String): Ios = if (palFor(clock).night) IosNight else IosDay

/** El color de un botón según el nombre que lleva en la configuración del PC. */
internal fun Ios.tone(name: String): Color = when (name) {
    "red" -> red
    "amber" -> yellow
    "green" -> green
    "teal" -> teal
    else -> orange
}

/** Qué aspecto tiene Vega: «Vega viva» (el de siempre) o «Cristal». Se cambia en «Más» y se recuerda. */
internal object Aspect {
    private var prefs: android.content.SharedPreferences? = null
    private var state by mutableStateOf(false)
    var cristal: Boolean
        get() = state
        set(v) {
            state = v
            prefs?.edit()?.putBoolean(KEY, v)?.apply()
        }

    fun load(p: android.content.SharedPreferences) {
        prefs = p
        state = p.getBoolean(KEY, false)
        loadPanel(p)
    }

    private const val KEY = "aspecto_cristal"

    /** El inicio del aspecto «Cristal»: StandBy (como un iPhone tumbado en su soporte, por defecto) o el panel de tarjetas. */
    private var panelState by mutableStateOf(false)
    var panel: Boolean
        get() = panelState
        set(v) {
            panelState = v
            prefs?.edit()?.putBoolean(PANEL_KEY, v)?.apply()
        }

    fun loadPanel(p: android.content.SharedPreferences) {
        panelState = p.getBoolean(PANEL_KEY, false)
        ledState = p.getBoolean(LED_KEY, true)
        bentoState = p.getBoolean(BENTO_KEY, true)
        bentoLayoutState = p.getString(BENTO_LAYOUT_KEY, "") ?: ""
    }

    private const val PANEL_KEY = "inicio_panel"

    /** El inicio «Panel LED» (toda la pantalla es un panel de puntos). Si está, manda sobre «Ambiente» y el panel. */
    private var ledState by mutableStateOf(true)
    var led: Boolean
        get() = ledState
        set(v) {
            ledState = v
            prefs?.edit()?.putBoolean(LED_KEY, v)?.apply()
        }

    private const val LED_KEY = "inicio_led"

    /** El inicio «Bento» (una rejilla de bloques; los avisos se ven en grande del color de su app). Va por defecto. */
    private var bentoState by mutableStateOf(true)
    var bento: Boolean
        get() = bentoState
        set(v) {
            bentoState = v
            prefs?.edit()?.putBoolean(BENTO_KEY, v)?.apply()
        }

    private const val BENTO_KEY = "inicio_bento"

    /** Qué enseña cada bloque del Bento («clock,vega,next,…», como lo escribe Flutter); vacío, los de siempre. */
    private var bentoLayoutState by mutableStateOf("")
    var bentoLayout: String
        get() = bentoLayoutState
        set(v) {
            bentoLayoutState = v
            prefs?.edit()?.putString(BENTO_LAYOUT_KEY, v)?.apply()
        }

    private const val BENTO_LAYOUT_KEY = "bento_bloques"

    /** Qué inicio se ve: «led», «bento», «ambiente» o «panel». */
    var home: String
        get() = if (bento) "bento" else if (led) "led" else if (panel) "panel" else "ambiente"
        set(v) {
            bento = v == "bento"
            led = v == "led"
            panel = v == "panel"
        }
}

// ───────────────────────── formas ─────────────────────────

/**
 * Rectángulo con esquinas continuas (como los iconos de iOS). Cada esquina es una curva que empieza a 1,6 × `radius` del
 * vértice y entra sin codo (la curvatura crece desde cero); a la vista equivale a una esquina redonda de `radius`.
 */
internal class Squircle(private val radius: Dp) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline {
        val r = with(density) { radius.toPx() }
        val l = minOf(r * 1.6f, size.minDimension / 2f)
        val a = l * 0.1f
        val w = size.width
        val h = size.height
        val p = Path().apply {
            moveTo(l, 0f)
            lineTo(w - l, 0f)
            cubicTo(w - a, 0f, w, a, w, l)
            lineTo(w, h - l)
            cubicTo(w, h - a, w - a, h, w - l, h)
            lineTo(l, h)
            cubicTo(a, h, 0f, h - a, 0f, h - l)
            lineTo(0f, l)
            cubicTo(0f, a, a, 0f, l, 0f)
            close()
        }
        return Outline.Generic(p)
    }

    override fun equals(other: Any?) = other is Squircle && other.radius == radius
    override fun hashCode() = radius.hashCode()
}

// ───────────────────────── movimiento ─────────────────────────

/** Los muelles de iOS: rápido (botones), suave (cambios de tamaño) y con rebote (lo que aparece). */
internal object Springs {
    fun <T> snappy(): SpringSpec<T> = spring(dampingRatio = 0.82f, stiffness = 420f)
    fun <T> smooth(): SpringSpec<T> = spring(dampingRatio = 1f, stiffness = 170f)
    fun <T> bouncy(): SpringSpec<T> = spring(dampingRatio = 0.7f, stiffness = 260f)
}

// ───────────────────────── letra ─────────────────────────

/**
 * Inter (licencia OFL, en res/font): la letra libre más parecida a la de Apple. Es variable: el peso y el tamaño óptico se
 * eligen al usarla. «Text» (tamaño óptico 14) para la letra pequeña y «Display» (32) para la grande, como hace Apple con
 * SF Pro Text y SF Pro Display.
 */
@OptIn(androidx.compose.ui.text.ExperimentalTextApi::class)
private fun inter(opsz: Float) = FontFamily(
    listOf(400, 500, 600, 700).map { w ->
        androidx.compose.ui.text.font.Font(
            com.asistente.personal.R.font.inter, FontWeight(w),
            variationSettings = androidx.compose.ui.text.font.FontVariation.Settings(
                androidx.compose.ui.text.font.FontVariation.weight(w),
                androidx.compose.ui.text.font.FontVariation.Setting("opsz", opsz),
            ),
        )
    },
)

internal object T3 {
    private val text = inter(14f)
    private val display = inter(32f)
    private fun family(size: TextUnit) = if (size.value >= 20f) display else text

    /** El espaciado de Apple: un poco apretado en la letra de lectura, más en la grande. */
    private fun track(size: TextUnit) = when {
        size.value >= 40f -> (-0.03f * size.value).sp
        size.value >= 20f -> (-0.018f * size.value).sp
        size.value >= 15f -> (-0.012f * size.value).sp
        else -> 0.sp
    }

    /** Sombra suave para el texto que va directamente sobre el fondo de pantalla. */
    private val wallShadow = Shadow(Color.Black.copy(alpha = 0.25f), Offset(0f, 1.5f), 10f)

    /** La hora grande, como la de la pantalla de bloqueo. */
    fun clock(size: TextUnit, color: Color) = TextStyle(
        fontFamily = display, fontWeight = FontWeight.SemiBold, fontSize = size, lineHeight = size,
        letterSpacing = track(size), color = color, fontFeatureSettings = "tnum", shadow = wallShadow,
    )

    /** Texto sobre el fondo de pantalla (con sombra para que se lea). */
    fun onWall(size: TextUnit, color: Color, weight: FontWeight = FontWeight.SemiBold) = TextStyle(
        fontFamily = family(size), fontWeight = weight, fontSize = size, letterSpacing = track(size), color = color, shadow = wallShadow,
    )

    fun title(size: TextUnit, color: Color, weight: FontWeight = FontWeight.Bold) = TextStyle(
        fontFamily = family(size), fontWeight = weight, fontSize = size, lineHeight = size * 1.15f,
        letterSpacing = track(size), color = color, fontFeatureSettings = "tnum",
    )

    fun text(size: TextUnit, color: Color, weight: FontWeight = FontWeight.Normal, line: TextUnit = TextUnit.Unspecified) = TextStyle(
        fontFamily = family(size), fontWeight = weight, fontSize = size, lineHeight = line,
        letterSpacing = track(size), color = color, fontFeatureSettings = "tnum",
    )

    /** Cabeceras de sección: versalitas pequeñas y grises. */
    fun caps(color: Color) = TextStyle(
        fontFamily = text, fontWeight = FontWeight.Medium, fontSize = 12.sp, letterSpacing = 0.2.sp, color = color,
    )
}

// ───────────────────────── fondo de pantalla ─────────────────────────

/**
 * El fondo de pantalla: un degradado con manchas de luz difuminadas, como los fondos de iOS. Es lo que se ve a través del
 * cristal. `accent` tiñe la mancha de abajo a la derecha (el color de la portada de la canción o del juego) y cambia despacio.
 */
@Composable
internal fun Wallpaper(p: Ios, accent: Color?, modifier: Modifier = Modifier) {
    val tone by animateColorAsState(accent ?: if (p.night) Color(0xFF3B5BFF) else Color(0xFFFF8A4C), tween(1200), label = "fondo")
    Canvas(modifier) {
        val w = size.width
        val h = size.height
        if (p.night) {
            drawRect(Brush.verticalGradient(listOf(Color(0xFF050814), Color(0xFF0B1433), Color(0xFF060A1C))))
            blob(Color(0xFF1E4BFF), 0.18f * w, 1.05f * h, 0.62f * w, 0.85f)
            blob(Color(0xFF6D35E8), 0.72f * w, 0.05f * h, 0.45f * w, 0.55f)
            blob(tone, 0.98f * w, 0.92f * h, 0.42f * w, 0.6f)
            blob(Color(0xFF38BDF8), 0.42f * w, 0.55f * h, 0.22f * w, 0.18f)
        } else {
            drawRect(Brush.verticalGradient(listOf(Color(0xFF6E9BFF), Color(0xFF3D63F0), Color(0xFF2846C9))))
            blob(Color(0xFF9FE3FF), 0.06f * w, -0.05f * h, 0.5f * w, 0.95f)
            blob(Color(0xFFB57CFF), 0.66f * w, 0.25f * h, 0.36f * w, 0.55f)
            blob(tone, 1.0f * w, 1.08f * h, 0.55f * w, 0.95f)
            blob(Color(0xFFFF6FA8), 0.45f * w, 1.1f * h, 0.3f * w, 0.5f)
        }
    }
}

private fun DrawScope.blob(c: Color, x: Float, y: Float, r: Float, a: Float) {
    val at = Offset(x, y)
    drawCircle(Brush.radialGradient(listOf(c.copy(alpha = a), c.copy(alpha = 0f)), at, r), r, at)
}

/** El color un poco más claro, para la parte de arriba de los iconos (iOS los pinta con un degradado leve). */
internal fun Color.lighter(f: Float = 0.22f): Color = lerp(this, Color.White, f)
