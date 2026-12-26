package com.asistente.personal.ui3

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.viewinterop.AndroidView
import com.asistente.personal.net.ExpenseItem
import com.asistente.personal.net.ExpensesInfo
import com.asistente.personal.net.LinkStatus
import com.asistente.personal.net.TaskItem
import com.asistente.personal.ui.LayoutArgs
import com.asistente.personal.ui.keyState
import com.asistente.personal.ui.led.Mood
import com.asistente.personal.ui.led.countdownText
import com.asistente.personal.ui.liveSession
import com.asistente.personal.ui.livePosition
import com.asistente.personal.ui.lowBattery
import com.asistente.personal.ui.moodLabel
import com.asistente.personal.ui.sessionClock
import com.asistente.personal.ui.timerLeft
import com.asistente.personal.ui2.Ficha
import com.asistente.personal.ui2.HomeTiles
import com.asistente.personal.ui2.Outfit
import com.asistente.personal.ui2.ThemeMode
import com.asistente.personal.ui2.VegaDress
import com.asistente.personal.ui2.bigCountdown
import com.asistente.personal.ui2.board
import com.asistente.personal.ui2.deckGroups
import com.asistente.personal.ui2.deckLabel
import com.asistente.personal.ui2.dueLabel
import com.asistente.personal.ui2.lookOf
import com.asistente.personal.ui2.outfitFor
import com.asistente.personal.ui2.palFor
import com.asistente.personal.ui2.pcCalm
import com.asistente.personal.ui2.replyOf
import io.flutter.embedding.android.FlutterSurfaceView
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream

/*
 * El aspecto «Cristal» dibujado con Flutter (su biblioteca Cupertino imita los controles de iOS con sus medidas y sus muelles).
 * Flutter solo dibuja: todo lo demás (micrófono, cámara, el enlace con el PC, los servicios) sigue en Kotlin.
 *
 *   Kotlin ──«state» (JSON, cuando cambia)──▶ Dart        lo que hay que enseñar, ya calculado (textos, cuentas atrás…)
 *   Kotlin ──«image» (PNG, una vez por imagen)─▶ Dart     portadas e iconos de apps, por clave
 *   Kotlin ──«pulse» / «glance»──────────────▶ Dart      la boca con la voz y hacia dónde mira la cara
 *   Dart ────«act» (nombre y argumento)───────▶ Kotlin    un toque: pulsar un botón, abrir la música, cambiar un ajuste…
 *
 * El código de Dart está en `vega_flutter/` (en la raíz del repositorio).
 */

private const val ENGINE_ID = "vega"
private const val CHANNEL = "vega/ui"

/** El motor de Flutter, uno para toda la app (arrancarlo tarda; se crea la primera vez que hace falta y se queda). */
internal object VegaFlutter {
    fun engine(context: Context): FlutterEngine =
        FlutterEngineCache.getInstance().get(ENGINE_ID) ?: FlutterEngine(context.applicationContext).also {
            it.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
            FlutterEngineCache.getInstance().put(ENGINE_ID, it)
        }

    /** En las pruebas (Robolectric) no hay motor de Flutter: se dibuja la versión de Compose de `ui3`. */
    val available: Boolean by lazy { android.os.Build.FINGERPRINT != "robolectric" }
}

/** Lo que hacen los toques de Flutter que no son de `ScreenActions` (abrir y cerrar cosas de la pantalla). */
internal class CristalNav(
    val showMore: Boolean,
    val setMore: (Boolean) -> Unit,
    val edit: (String) -> Unit,
    /** Espacio a la derecha que ocupa el riel de estado (dp), para que Flutter no dibuje debajo. */
    val railInset: Float,
    val sleepFade: Float,
    /**
     * Los márgenes seguros de la pantalla (dp: izquierda, arriba, derecha, abajo). La vista de Flutter dentro de Compose no
     * los recibe, así que se mandan a mano; si no, dibuja debajo del riel y del hueco de la cámara.
     */
    val safe: FloatArray = FloatArray(4),
    /** La pantalla de Flutter abierta encima del inicio («gastos», «moodle») o null. */
    val page: String? = null,
    /** Cerrar esa pantalla (atrás de iOS o deslizar desde el borde). */
    val closePage: () -> Unit = {},
    /** Vega duerme y lo dibuja Flutter (con el inicio «Ambiente»). */
    val asleep: Boolean = false,
)

/** La pantalla de inicio (y su hoja de Ajustes) dibujada por Flutter. */
@Composable
internal fun CristalFlutter(x: LayoutArgs, nav: CristalNav, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val engine = remember { VegaFlutter.engine(context) }
    val channel = remember { MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL) }
    val handlers = rememberUpdatedState(actionsFor(x, nav))
    val sent = remember { HashSet<String>() }

    DisposableEffect(channel) {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "act" -> {
                    val name = call.argument<String>("name").orEmpty()
                    val arg = call.argument<Any>("arg")
                    handlers.value[name]?.invoke(arg)
                    result.success(null)
                }
                // Dart arrancó (o volvió a arrancar): hay que mandarle todo otra vez.
                "hello" -> {
                    sent.clear()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        engine.lifecycleChannel.appIsResumed()
        onDispose {
            channel.setMethodCallHandler(null)
            engine.lifecycleChannel.appIsPaused()
        }
    }

    val images = LinkedHashMap<String, ImageBitmap>()
    val state = snapshot(x, nav, images).toString()
    LaunchedEffect(state) {
        // Primero las imágenes nuevas, para que el estado ya las encuentre.
        images.forEach { (key, bmp) ->
            if (sent.add(key)) channel.invokeMethod("image", mapOf("key" to key, "bytes" to png(bmp)))
        }
        channel.invokeMethod("state", state)
    }
    LaunchedEffect(x.m.pulse) { if (x.m.pulse > 0) channel.invokeMethod("pulse", x.m.pulseAmount.toDouble()) }
    LaunchedEffect(x.glance?.seq) { x.glance?.let { channel.invokeMethod("glance", listOf(it.x.toDouble(), it.y.toDouble())) } }

    AndroidView(
        // Una superficie propia (no una textura): la gráfica no tiene que copiar toda la pantalla de Flutter en cada cuadro.
        // Lo de Compose que va encima (el riel, los editores) se dibuja igual sobre ella.
        factory = { ctx -> FlutterView(ctx, FlutterSurfaceView(ctx)).apply { attachToFlutterEngine(engine) } },
        onRelease = { it.detachFromFlutterEngine() },
        modifier = modifier,
    )
}

private fun png(b: ImageBitmap): ByteArray = ByteArrayOutputStream().use {
    b.asAndroidBitmap().compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
    it.toByteArray()
}

private fun argb(c: Color) = c.toArgb()

/** Clave de una imagen: cambia si la imagen cambia (otra portada, otro icono). */
private fun key(kind: String, b: ImageBitmap?, images: MutableMap<String, ImageBitmap>): String? {
    b ?: return null
    val k = "$kind@${System.identityHashCode(b)}"
    images[k] = b
    return k
}

/** Lo que tiene que enseñar Flutter, ya calculado. Se vuelve a calcular en cada recomposición (como mucho una vez por segundo). */
@Composable
private fun snapshot(x: LayoutArgs, nav: CristalNav, images: MutableMap<String, ImageBitmap>): JSONObject {
    val m = x.m
    val ui = m.ui
    val t = ui.telemetry
    val gaming = ui.game != null
    val o = JSONObject()
    o.put("night", palFor(m.clock).night)
    o.put("clock", m.clock)
    o.put("date", m.date.replaceFirstChar { it.uppercase() })
    o.put("mood", if (nav.asleep) "SLEEP" else x.mood.name)
    putSleep(o, x, nav.asleep)
    o.put("moodLabel", moodLabel(x.mood, ui.assistant))
    o.put("assistant", ui.assistant.ifEmpty { "Vega" })
    o.put("confirming", ui.pending != null)
    o.put("pendingId", ui.pending?.id ?: "")
    o.put("secondsLeft", x.secondsLeft)
    o.put("canAct", x.canAct)
    o.put("timer", timerLeft(m)?.let { countdownText(it) } ?: "")
    // Lo que cambia el inicio «Bento» según el momento: un Pomodoro en marcha (su bloque grande) y la partida en juego.
    ui.study?.takeIf { it.phase == "focus" || it.phase == "break" }?.let { st ->
        o.put(
            "studyNow",
            JSONObject().put("phase", st.phase).put("course", st.course).put("length", st.lengthS)
                .put("left", com.asistente.personal.ui2.studyLeft(st, ui.studyAt, m.clockMs())),
        )
    }
    ui.game?.match?.let { match ->
        o.put(
            "matchNow",
            JSONObject().put("title", match.title).put("score", match.score).put("colors", JSONArray(match.colors))
                .put("clock", com.asistente.personal.ui.matchSeconds(match, ui.gameAt, m.clockMs())?.let { com.asistente.personal.ui.sessionClock(it) } ?: ""),
        )
    }
    o.put(
        "link",
        if (m.brainOnPhone) "" else when (ui.link) {
            LinkStatus.OPEN -> ""
            LinkStatus.CONNECTING -> "Conectando…"
            LinkStatus.RECONNECTING -> "Reconectando…"
            LinkStatus.DENIED -> "Sin permiso"
        },
    )
    o.put("update", m.updateAvailable)
    o.put("mic", m.listening && m.micOn)
    o.put("linked", ui.link == LinkStatus.OPEN || m.brainOnPhone)
    // Sin el PC (en la calle): de cuándo es lo guardado de cada cosa y cuánto espera a mandarse.
    val pc = ui.link == LinkStatus.OPEN
    o.put("pcLink", pc)
    // Qué haces en el PC (solo el tipo de programa y cuánto llevas sin tocar nada), para que la cara de Vega reaccione.
    t?.activity?.let { kind -> o.put("activity", JSONObject().put("kind", kind).put("idle", t.idleS ?: 0)) }
    o.put("queued", ui.queued)
    o.put(
        "savedAgo",
        JSONObject().apply {
            if (!pc) for ((type, at) in ui.savedAt) put(type, com.asistente.personal.ui.timeAgo(at / 1000.0, m.wallMs))
        },
    )
    o.put("sheet", nav.showMore)
    o.put("railInset", nav.railInset.toDouble())
    o.put("safe", JSONArray().apply { nav.safe.forEach { put(it.toDouble()) } })
    o.put("fade", nav.sleepFade.toDouble())
    o.put("page", nav.page ?: "")
    putExpenses(o, ui.expenses)
    putTasks(o, ui.tasks, m.wallMs / 1000)
    ui.camera.let { c ->
        o.put("camera", JSONObject().put("available", c.available).put("on", c.on).put("busy", c.busy).put("facing", c.facing).put("torch", c.torch).put("zoom", c.zoom.toDouble()))
    }
    // Los últimos buenos días (el resumen de la mañana): el Bento los enseña en una tarjeta cuando llegan.
    ui.messages.lastOrNull { it.role == com.asistente.personal.state.Role.NOTE && it.text.startsWith("Buenos días") }?.let {
        o.put("morning", JSONObject().put("id", it.id).put("text", it.text))
    }
    val (who, line, bad) = replyOf(m)
    o.put("reply", JSONObject().put("who", who).put("line", line).put("bad", bad))

    val outfit = if (!VegaDress.on) Outfit.NONE else outfitFor(gaming, ui.study?.phase.let { it != null && it != "idle" }, ui.media?.playing == true)
    o.put(
        "face",
        JSONObject().put("outfit", outfit.name)
            .put("hot", (t?.gpuTemp ?: 0) >= 78 || m.batteryHeat == com.asistente.personal.ui.BatteryHeat.HOT)
            .put("low", lowBattery(m.battery, m.charging)).put("game", gaming)
            .put("bob", outfit == Outfit.HEADPHONES && x.mood == Mood.IDLE)
            .put("accent", (if (gaming) m.gameAccent else if (ui.media != null) m.mediaAccent else null)?.let(::argb) ?: JSONObject.NULL),
    )

    if (t != null) {
        val load = if (gaming) t.gpuUtil ?: t.cpu else t.cpu
        o.put(
            "pc",
            JSONObject().put("load", load).put("temp", t.gpuTemp ?: JSONObject.NULL)
                .put("ram", if (t.ramTotal > 0) t.ramUsed / t.ramTotal else JSONObject.NULL)
                .put("calm", pcCalm(t, gaming)),
        )
    }
    o.put("notes", ui.pcNotes.size)
    // Los últimos avisos del PC (el más nuevo primero), para que la isla de Vega cuente los que acaban de llegar.
    o.put(
        "noteList",
        JSONArray(
            ui.pcNotes.sortedByDescending { it.at }.take(4).map {
                JSONObject().put("id", it.id).put("app", it.app).put("title", it.title).put("body", it.body).put("fresh", it.id in ui.freshNotes)
                    .put("icon", key("note:${it.icon}", m.noteIcons[it.icon], images) ?: JSONObject.NULL)
                    .put("photo", key("note:${it.photo}", m.noteIcons[it.photo], images) ?: JSONObject.NULL)
            },
        ),
    )

    val game = ui.game
    val media = ui.media
    when {
        game != null -> {
            val match = game.match
            o.put("now", "game")
            o.put(
                "game",
                JSONObject().put("name", game.name).put("source", game.source)
                    .put("session", sessionClock(liveSession(game, ui.gameAt, m.clockMs, tickMs = 15_000)))
                    .put("score", match?.score.orEmpty()).put("match", match?.title.orEmpty())
                    .put("gpu", t?.gpuUtil ?: JSONObject.NULL).put("gpuTemp", t?.gpuTemp ?: JSONObject.NULL)
                    .put("art", key("game", m.gameArt, images) ?: JSONObject.NULL).put("accent", argb(m.gameAccent)),
            )
        }
        media != null -> {
            o.put("now", "music")
            o.put(
                "media",
                JSONObject().put("title", media.title).put("artist", media.artist).put("playing", media.playing)
                    .put("pos", livePosition(media, ui.mediaAt, m.clockMs)).put("dur", media.duration)
                    .put("art", key("media", m.mediaArt, images) ?: JSONObject.NULL).put("accent", argb(m.mediaAccent)),
            )
        }
        else -> o.put("now", "alerts")
    }
    putPage(o, x, nav.page, images)
    val upcoming = JSONArray()
    t?.upcoming.orEmpty().forEach { u ->
        upcoming.put(
            JSONObject().put("kind", u.kind).put("text", u.text).put("left", countdownText(u.dueIn - x.elapsed))
                .put("leftS", (u.dueIn - x.elapsed).coerceAtLeast(0)),
        )
    }
    o.put("upcoming", upcoming)

    val pal = palFor(m.clock)
    val fichas = JSONArray()
    HomeTiles.list.forEach { f ->
        val l = lookOf(f, x, pal)
        fichas.put(JSONObject().put("key", f.key).put("name", l.name).put("icon", l.icon).put("value", l.value).put("sub", l.sub).put("alert", l.alert))
    }
    o.put("fichas", fichas)
    // Todas, para los bloques del Bento (que pueden enseñar cualquiera aunque no esté elegida).
    o.put(
        "fichasAll",
        JSONArray(
            Ficha.entries.map { f ->
                val l = lookOf(f, x, pal)
                JSONObject().put("key", f.key).put("name", l.name).put("icon", l.icon).put("value", l.value).put("sub", l.sub).put("alert", l.alert)
            },
        ),
    )

    fun action(a: com.asistente.personal.net.DeckAction, short: Boolean) = JSONObject()
        .put("id", a.id).put("label", if (short) deckLabel(a.label) else keyState(a, ui.media).label)
        .put("icon", a.icon).put("color", a.color).put("art", key("icon:${a.id}", m.icons[a.id], images) ?: JSONObject.NULL)
    o.put("quick", JSONArray(ui.actions.filter { it.quick }.take(6).map { action(it, false) }))
    o.put(
        "groups",
        JSONArray(deckGroups(ui.actions).map { (name, list) -> JSONObject().put("name", name).put("items", JSONArray(list.map { action(it, true) })) }),
    )

    o.put(
        "settings",
        JSONObject().put("brainOnPhone", m.brainOnPhone)
            .put("brainStatus", m.brainLabel.removePrefix("IA: ").takeIf { it != "PC" && it != "teléfono" } ?: "")
            .put("voice", ui.voices.firstOrNull { it.id == ui.voice }?.label ?: "")
            .put("touch", m.touchFeel.label).put("dress", VegaDress.on).put("theme", ThemeMode.mode).put("standby", !Aspect.panel).put("home", Aspect.home)
            .put("bento", Aspect.bentoLayout)
            .put("tiles", JSONArray(HomeTiles.list.map { it.key }))
            .put("allTiles", JSONArray(Ficha.entries.map { JSONObject().put("key", it.key).put("label", it.label) })),
    )
    return o
}

/**
 * Lo que solo necesita la pantalla abierta (Avisos, Música, Juego, Chat): se manda mientras está abierta, para que el estado de
 * siempre no crezca (la letra de una canción o la lista de avisos no hacen falta en el inicio).
 */
@Composable
private fun putPage(o: JSONObject, x: LayoutArgs, page: String?, images: MutableMap<String, ImageBitmap>) {
    val m = x.m
    val ui = m.ui
    when (page) {
        "avisos" -> o.put(
            "noteGroups",
            JSONArray(
                com.asistente.personal.ui2.groupNotes(ui.pcNotes).map { g ->
                    JSONObject().put("app", g.app).put("icon", key("note:${g.icon}", m.noteIcons[g.icon], images) ?: JSONObject.NULL)
                        .put(
                            "notes",
                            JSONArray(
                                g.notes.map {
                                    JSONObject().put("id", it.id).put("title", it.title).put("body", it.body.replace('\n', ' '))
                                        .put("photo", key("note:${it.photo}", m.noteIcons[it.photo], images) ?: JSONObject.NULL)
                                        .put("ago", com.asistente.personal.ui.timeAgo(it.at, m.wallMs)).put("fresh", it.id in ui.freshNotes)
                                },
                            ),
                        )
                },
            ),
        )
        "musica" -> {
            val media = ui.media ?: return
            o.put(
                "mediaMore",
                JSONObject().put("app", media.app).put("album", media.album).put("canPrevious", media.canPrevious).put("canNext", media.canNext),
            )
            val ly = m.lyrics
            o.put(
                "lyrics",
                if (ly == null) JSONObject.NULL
                else JSONObject().put("synced", ly.synced).put("instrumental", ly.instrumental)
                    .put("lines", JSONArray(ly.lines.map { JSONObject().put("t", it.t).put("text", it.text) })),
            )
        }
        "juego" -> {
            val g = ui.game ?: return
            val match = g.match
            val info = JSONObject()
                .put("developer", g.developer).put("released", g.released).put("summary", g.summary)
                .put("hours", g.hours?.let { com.asistente.personal.ui.hoursLabel(it) } ?: "")
                .put("size", g.sizeGb?.let { "%.1f GB".format(java.util.Locale.forLanguageTag("es"), it) } ?: "")
                .put("rating", g.rating ?: JSONObject.NULL)
                .put("chips", JSONArray((g.genres + g.tags).distinct().take(5)))
                .put("players", g.players?.let { com.asistente.personal.ui.playersLabel(it) } ?: "")
                .put("friends", if (g.friends.isEmpty()) "" else com.asistente.personal.ui.friendsLabel(g.friends))
                .put("achievements", g.achievements ?: JSONObject.NULL).put("achUnlocked", g.achUnlocked ?: JSONObject.NULL)
                .put("achRecent", JSONArray(g.achRecent.take(3)))
                .put("news", JSONArray(g.news.take(3).map { it.title }))
            if (match != null) {
                info.put(
                    "match",
                    JSONObject().put("title", match.title).put("score", match.score).put("hint", match.hint)
                        .put("colors", JSONArray(match.colors))
                        .put("clock", com.asistente.personal.ui.matchSeconds(match, ui.gameAt, m.clockMs())?.let { com.asistente.personal.ui.sessionClock(it) } ?: "")
                        .put("stats", JSONArray(match.stats.take(6).map { (k, v) -> JSONObject().put("label", k).put("value", v) }))
                        .put("feed", JSONArray(match.feed.take(3))),
                )
            }
            // La gráfica de la sesión: GPU y temperatura (las últimas lecturas).
            info.put("samples", JSONArray(m.gameSamples.takeLast(90).map { JSONArray().put(it.gpu ?: -1).put(it.temp ?: -1) }))
            info.put(
                "actions",
                JSONArray(
                    com.asistente.personal.ui.GAME_ACTIONS.mapNotNull { id -> ui.actions.firstOrNull { it.id == id } }
                        .map { JSONObject().put("id", it.id).put("label", it.label).put("icon", it.icon) },
                ),
            )
            o.put("gameMore", info)
        }
        "mesa" -> {
            // Mientras la Mesa está abierta, el PC manda el volumen y el fondo cada dos segundos.
            LaunchedEffect(Unit) {
                while (true) {
                    x.a.deskRefresh()
                    kotlinx.coroutines.delay(2000)
                }
            }
            val d = ui.desk
            o.put(
                "desk",
                if (d == null) JSONObject.NULL
                else JSONObject()
                    .put("apps", JSONArray(d.apps.map { JSONObject().put("key", it.key).put("label", it.label).put("volume", it.volume.toDouble()).put("muted", it.muted) }))
                    .put("wallAvailable", d.wallpaperAvailable).put("wallpaper", d.wallpaper).put("paused", d.paused)
                    .put(
                        "suggestions",
                        JSONArray(d.suggestions.take(3).map { JSONObject().put("id", it.id).put("title", it.title).put("thumb", key("wall:${it.id}", m.wallpaperThumbs[it.id], images) ?: JSONObject.NULL) }),
                    ),
            )
        }
        "estudio" -> {
            val st = ui.study ?: com.asistente.personal.net.StudyInfo()
            // Lo que quedaba cuando llegó del PC, ya descontado lo que pasó desde entonces (Flutter sigue contando).
            val left = com.asistente.personal.ui2.studyLeft(st, ui.studyAt, m.clockMs())
            o.put(
                "study",
                JSONObject().put("phase", st.phase).put("course", st.course).put("left", left).put("length", st.lengthS).put("round", st.round)
                    .put("focusMin", st.focusMin).put("breakMin", st.breakMin).put("todayMin", st.todayMin).put("weekMin", st.weekMin)
                    .put("byCourse", JSONArray(st.byCourse.map { (c, min) -> JSONObject().put("course", c).put("min", min) }))
                    .put("streak", st.streak).put("streakToday", st.streakToday).put("courses", JSONArray(st.courses)),
            )
        }
        "gimnasio" -> {
            val st = ui.streak
            o.put(
                "streak",
                if (st == null) JSONObject.NULL
                else JSONObject().put("count", st.count).put("best", st.best).put("total", st.total).put("today", st.today)
                    .put("alive", st.alive).put("restLeft", st.restLeft).put("heat", st.heat.toDouble())
                    .put("status", com.asistente.personal.ui2.rachaStatus(st)).put("days", JSONArray(st.days)),
            )
        }
        "chat" -> o.put(
            "chat",
            JSONArray(
                com.asistente.personal.ui.recentChat(ui.messages, 12).map {
                    JSONObject().put("role", it.role.name).put("text", it.text).put("streaming", it.streaming)
                },
            ),
        )
    }
}

/** Vega dormida (lo dibuja Flutter): qué la despierta, lo próximo y si se puede encender el PC desde aquí. */
private fun putSleep(o: JSONObject, x: LayoutArgs, asleep: Boolean) {
    if (!asleep) {
        o.put("sleep", JSONObject.NULL)
        return
    }
    val m = x.m
    val message = if (m.sleeping) "Dormida · toca la pantalla para despertarme" else when (m.ui.pcOff) {
        "restart" -> "El PC se está reiniciando · vuelvo enseguida"
        "sleep" -> "El PC está en suspensión · me despierto cuando lo despiertes"
        else -> "El PC está apagado · me despierto cuando lo enciendas"
    }
    val next = com.asistente.personal.ui.nextAlert(m.ui.telemetry?.upcoming.orEmpty(), m.ui.telemetryAt, m.nowMs, m.wallMs, m.localNext)
    o.put(
        "sleep",
        JSONObject().put("message", message).put("manual", m.sleeping)
            .put("next", next?.let { com.asistente.personal.ui.nextAlertLabel(it, m.wallMs) } ?: "")
            .put("canWakePc", m.canWakePc && !m.sleeping && m.ui.pcOff != "restart").put("wakeNote", m.wakeNote ?: "")
            .put("battery", m.battery).put("charging", m.charging),
    )
}

/** Los gastos del mes, para la pantalla «Gastos» de Flutter. */
private fun putExpenses(o: JSONObject, e: ExpensesInfo?) {
    val x = e ?: ExpensesInfo()
    fun item(i: ExpenseItem) = JSONObject().put("id", i.id).put("amount", i.amount).put("category", i.category).put("note", i.note).put("at", i.at)
    o.put(
        "expenses",
        JSONObject()
            .put("label", x.label)
            .put("total", x.total)
            .put("week", x.week)
            .put("byCategory", JSONArray().apply { x.byCategory.forEach { (c, v) -> put(JSONObject().put("category", c).put("amount", v)) } })
            .put("pending", JSONArray().apply { x.pending.forEach { put(item(it)) } })
            .put("recent", JSONArray().apply { x.recent.forEach { put(item(it)) } })
            .put("categories", JSONArray(x.categories.ifEmpty { listOf("comida", "transporte", "universidad", "ocio", "compras", "salud", "servicios", "otros") })),
    )
}

/** Las entregas de Moodle ya repartidas (vencidas, hoy, esta semana, después) y con cuánto falta; null mientras se leen. */
private fun putTasks(o: JSONObject, tasks: List<TaskItem>?, now: Long) {
    if (tasks == null) {
        o.put("tasks", JSONObject.NULL)
        return
    }
    val lanes = board(tasks, now)
    o.put(
        "tasks",
        JSONArray().apply {
            lanes.forEach { (lane, list) ->
                list.forEach { t ->
                    put(
                        JSONObject().put("uid", t.uid).put("title", t.title).put("course", t.course).put("lane", lane.name.lowercase())
                            .put("left", dueLabel(t.due, now)).put("big", bigCountdown(t.due, now)),
                    )
                }
            }
        },
    )
}

/** Cada toque que puede mandar Flutter, por nombre. */
@Composable
private fun actionsFor(x: LayoutArgs, nav: CristalNav): Map<String, (Any?) -> Unit> {
    val a = x.a
    val pal = palFor(x.m.clock)
    val opens = HomeTiles.list.associate { f -> f.key to lookOf(f, x, pal).onOpen }
    fun num(v: Any?) = (v as? Number)?.toFloat()
    return mapOf(
        "press" to { v -> (v as? String)?.let(x.press) },
        "edit" to { v -> (v as? String)?.let(nav.edit) },
        "more" to { v -> if (v == true) x.onMore() else nav.setMore(false) },
        "chat" to { _ -> x.onChat() },
        "music" to { _ -> x.onOpenMusic() },
        "game" to { _ -> x.onOpenGame() },
        "mesa" to { _ -> x.onMesa() },
        "notes" to { _ -> x.onOpenNotes() },
        "ficha" to { v -> opens[v as? String]?.invoke() },
        "face" to { _ -> if (x.m.ui.link != LinkStatus.OPEN && !x.m.brainOnPhone) a.retryNow() else a.attention() },
        "camera" to { _ -> a.toggleCamera() },
        "mic" to { _ -> a.toggleMic() },
        "sleep" to { _ -> a.sleep() },
        "update" to { _ -> a.update() },
        "media" to { v -> (v as? String)?.let(a.mediaControl) },
        "brain" to { _ -> a.toggleBrain() },
        "voice" to { _ -> a.nextVoice() },
        "touch" to { _ -> a.nextTouchFeel() },
        "dress" to { v -> VegaDress.on = v == true },
        "aspect" to { v -> Aspect.cristal = v == true },
        "standby" to { v -> Aspect.panel = v != true },
        "home" to { v -> (v as? String)?.let { Aspect.home = it } },
        "bento" to { v -> (v as? String)?.let { Aspect.bentoLayout = it } },
        // Abrir cualquier pantalla (el «+» del Panel LED), esté o no entre las fichas elegidas.
        "open" to { v ->
            when (v) {
                "moodle" -> x.onTablero()
                "gastos" -> x.onExpenses()
                "estudio" -> x.onStudy()
                "gimnasio" -> x.onRacha()
            }
        },
        "theme" to { v -> (v as? Number)?.let { ThemeMode.mode = it.toInt() } },
        "tile" to { v -> Ficha.of(v as? String ?: "")?.let(HomeTiles::toggle) },
        "facing" to { v -> (v as? String)?.let(a.cameraFacing) },
        "zoom" to { v -> num(v)?.let { a.cameraLook(null, it) } },
        "torch" to { v -> a.cameraLook(v == true, null) },
        "android" to { _ -> a.openAndroid() },
        "close" to { _ -> nav.closePage() },
        "expense" to { v ->
            (v as? Map<*, *>)?.let { e ->
                a.expenses(e["op"] as? String ?: "", (e["amount"] as? Number)?.toDouble() ?: 0.0, e["category"] as? String ?: "", (e["id"] as? Number)?.toInt())
            }
        },
        "taskDone" to { v -> (v as? String)?.let(a.taskDone) },
        "dismissNote" to { v -> a.dismissNote((v as? Number)?.toLong()) },
        "seek" to { v -> (v as? Number)?.toDouble()?.let(a.mediaSeek) },
        "deskVolume" to { v -> (v as? Map<*, *>)?.let { a.deskVolume(it["key"] as? String ?: "", (it["level"] as? Number)?.toFloat() ?: 0f, it["final"] == true) } },
        "deskMute" to { v -> (v as? Map<*, *>)?.let { a.deskMute(it["key"] as? String ?: "", it["muted"] == true) } },
        "deskWallpaper" to { v -> (v as? String)?.let(a.deskWallpaper) },
        "deskRandom" to { _ -> a.deskRandom() },
        "deskMore" to { _ -> a.deskMore() },
        "deskPause" to { v -> a.deskPause(v == true) },
        "study" to { v ->
            (v as? Map<*, *>)?.let {
                a.study(it["op"] as? String ?: "", it["course"] as? String ?: "", (it["focus"] as? Number)?.toInt() ?: 25, (it["break"] as? Number)?.toInt() ?: 5)
            }
        },
        "streakLight" to { v -> a.streakLight(v as? String) },
        "streakOut" to { v -> a.streakOut(v as? String) },
        "wake" to { _ -> a.wake() },
        "wakePc" to { _ -> a.wakePc() },
    )
}
