package com.asistente.personal.state

import com.asistente.personal.net.AssistantState
import com.asistente.personal.net.DeckAction
import com.asistente.personal.net.Voice
import com.asistente.personal.net.LinkStatus
import com.asistente.personal.net.ServerEvent
import com.asistente.personal.net.Telemetry
import java.util.Locale

/** Estado de la pantalla a partir de los eventos del servidor (igual que web/src/chat/reducer.ts). */

enum class Role { USER, ASSISTANT, ERROR, NOTE }

data class Message(
    val id: Int,
    val role: Role,
    val text: String,
    val streaming: Boolean = false,
    val meta: String? = null,
)

/** Acción sensible esperando la segunda pulsación. */
data class PendingConfirm(val id: String, val nonce: String, val message: String, val expiresIn: Int)

/**
 * Aviso corto: resultado de un botón («El PC se apagará en 15 s…»), un error o un
 * recordatorio (`reminder`: pasa por la cara en letras de LED).
 */
data class Notice(val seq: Int, val text: String, val ok: Boolean, val reminder: Boolean = false)

/** La cámara del teléfono como cámara de Windows. `busy`: se pidió un cambio y el PC aún no ha contestado. */
data class CameraInfo(
    val available: Boolean = false, val on: Boolean = false, val facing: String = "front", val busy: Boolean = false,
    /** Linterna (solo la trasera) y zoom (1 = sin zoom). */
    val torch: Boolean = false, val zoom: Float = 1f,
)

data class UiState(
    val camera: CameraInfo = CameraInfo(),
    /** La «Mesa» del PC (null hasta la primera lectura, o sin enlace). */
    val desk: com.asistente.personal.net.DeskInfo? = null,
    /** Las entregas de Moodle (null hasta la primera lectura; se conservan sin enlace: las fechas siguen valiendo). */
    val tasks: List<com.asistente.personal.net.TaskItem>? = null,
    /** La racha del gimnasio (null hasta la primera lectura; se conserva sin enlace). */
    val streak: com.asistente.personal.net.StreakInfo? = null,
    /** El modo estudio y cuándo llegó (para seguir la cuenta atrás sin esperar al PC). */
    val study: com.asistente.personal.net.StudyInfo? = null,
    val studyAt: Long = 0,
    /** Los gastos del mes (null hasta la primera lectura; se conservan sin enlace). */
    val expenses: com.asistente.personal.net.ExpensesInfo? = null,
    val actions: List<DeckAction> = emptyList(),
    val voices: List<Voice> = emptyList(),
    val voice: String = "",
    val pending: PendingConfirm? = null,
    val notice: Notice? = null,
    val link: LinkStatus = LinkStatus.CONNECTING,
    val retryInMs: Long? = null,
    val assistant: String = "",
    val model: String = "",
    val state: AssistantState = AssistantState.IDLE,
    val messages: List<Message> = emptyList(),
    val nextId: Int = 1,
    /** Cuenta de trozos recibidos: mueve la boca mientras llega la respuesta. */
    val tokenPulse: Int = 0,
    /** Última lectura del PC (null hasta la primera, o sin enlace). */
    val telemetry: Telemetry? = null,
    /** Cuándo llegó (reloj del teléfono, ms): con ella se cuentan atrás los temporizadores. */
    val telemetryAt: Long = 0,
    /**
     * Se mandó apagar, reiniciar o suspender el PC (shutdown/restart/sleep): al perder el
     * enlace, Vega se duerme en vez de mostrar «reconectando». Se borra al volver el enlace.
     */
    val pcOff: String? = null,
    /** Notificaciones del PC (la más nueva primero). */
    val pcNotes: List<com.asistente.personal.net.PcNote> = emptyList(),
    /** Ids de las que llegaron después de conectar (para resaltarlas): las de antes no son «nuevas». */
    val freshNotes: Set<Long> = emptySet(),
    /** Ya llegó la primera lista desde que se abrió el enlace. */
    val notesKnown: Boolean = false,
    /** Lo que suena en el PC (null = nada) y cuándo llegó (reloj del teléfono, ms). */
    val media: com.asistente.personal.net.MediaInfo? = null,
    val mediaAt: Long = 0,
    /** El juego abierto en el PC y cuándo (reloj del teléfono) llegó el aviso, para seguir contando la sesión. */
    val game: com.asistente.personal.net.GameInfo? = null,
    val gameAt: Long = 0,
    /** Los últimos juegos jugados (para la pestaña «Juego» cuando no hay ninguno abierto) y si hay cuenta de Steam. */
    val recentGames: List<com.asistente.personal.net.RecentGame> = emptyList(),
    /** Tus últimos clips de NVIDIA (página «Jugadas»). */
    val clips: List<com.asistente.personal.net.Clip> = emptyList(),
    val steamAccount: Boolean = false,
    /** Cuándo llegó del PC (ms desde 1970) lo que se ve sin enlace, por tipo: tasks, expenses, streak, notifications. */
    val savedAt: Map<String, Long> = emptyMap(),
    /** Cuántas cosas hechas sin enlace esperan a que vuelva el PC. */
    val queued: Int = 0,
)

sealed interface Action {
    data class Server(val event: ServerEvent) : Action
    data class Link(val status: LinkStatus, val retryInMs: Long? = null) : Action
    /** Se pidió encender, apagar o cambiar la cámara y el PC aún no ha contestado. */
    data object CameraBusy : Action
    /** Gestos de la «Mesa»: se ven al instante y el PC los confirma con su siguiente lectura. */
    data class DeskVolume(val key: String, val level: Float) : Action
    data class DeskMute(val key: String, val muted: Boolean) : Action
    data class DeskPaused(val paused: Boolean) : Action
    /** Se marcó una entrega como hecha: desaparece del tablero al instante. */
    data class TaskDone(val uid: String) : Action
    /** Se encendió o apagó un día de la llama: se ve al instante y el PC manda la cuenta buena enseguida. */
    data class StreakDay(val day: String, val on: Boolean, val isToday: Boolean) : Action
    data class Sent(val text: String) : Action
    data class LocalError(val text: String) : Action
    /** Un aviso del propio teléfono (p. ej. «el teléfono está caliente»): sale en lo que dice Vega. */
    data class LocalNotice(val text: String, val ok: Boolean) : Action
    data class ConfirmExpired(val nonce: String) : Action
    data class NoticeExpired(val seq: Int) : Action
    data class Telemetry(val data: com.asistente.personal.net.Telemetry, val at: Long) : Action
    data class Media(val media: com.asistente.personal.net.MediaInfo?, val at: Long) : Action
    data class Study(val study: com.asistente.personal.net.StudyInfo, val at: Long) : Action
    /** Llegó (o se leyó del teléfono) lo guardado de un tipo, de tal hora. */
    data class Saved(val type: String, val at: Long) : Action
    data class Queued(val count: Int) : Action
    /** Un gasto apuntado sin enlace: se ve ya en el mes (el PC manda las cuentas buenas al volver). */
    data class ExpenseOffline(val amount: Double, val category: String, val atSeconds: Long) : Action
    data class Game(
        val game: com.asistente.personal.net.GameInfo?,
        val at: Long,
        val recent: List<com.asistente.personal.net.RecentGame> = emptyList(),
        val account: Boolean = false,
    ) : Action
}

private fun UiState.notify(text: String, ok: Boolean, reminder: Boolean = false) =
    copy(notice = Notice((notice?.seq ?: 0) + 1, text, ok, reminder))

const val NOT_HEARD = "No te he oído. Prueba a hablar un poco más cerca del micrófono."

private fun seconds(ms: Int) = String.format(Locale.forLanguageTag("es"),"%.2f s", ms / 1000.0)

private fun UiState.push(role: Role, text: String, streaming: Boolean = false, meta: String? = null) =
    copy(messages = messages + Message(nextId, role, text, streaming, meta), nextId = nextId + 1)

private fun UiState.lastStreaming(): Message? = messages.lastOrNull()?.takeIf { it.streaming }

private fun UiState.replaceLast(m: Message) = copy(messages = messages.dropLast(1) + m)

fun reduce(s: UiState, action: Action): UiState = when (action) {
    is Action.CameraBusy -> s.copy(camera = s.camera.copy(busy = true))
    is Action.DeskVolume -> s.copy(desk = s.desk?.let { d -> d.copy(apps = d.apps.map { if (it.key == action.key) it.copy(volume = action.level, muted = if (action.level > 0f) false else it.muted) else it }) })
    is Action.DeskMute -> s.copy(desk = s.desk?.let { d -> d.copy(apps = d.apps.map { if (it.key == action.key) it.copy(muted = action.muted) else it }) })
    is Action.DeskPaused -> s.copy(desk = s.desk?.let { it.copy(paused = action.paused) })
    is Action.TaskDone -> s.copy(tasks = s.tasks?.filter { it.uid != action.uid })
    is Action.StreakDay -> s.copy(
        streak = (s.streak ?: com.asistente.personal.net.StreakInfo()).let { st ->
            val days = if (action.on) (st.days + action.day).distinct().sorted() else st.days - action.day
            if (!action.isToday) st.copy(days = days)
            else if (action.on) st.copy(days = days, today = true, alive = true, heat = 1f, count = if (st.today) st.count else st.count + 1)
            else st.copy(days = days, today = false, count = maxOf(0, st.count - (if (st.today) 1 else 0)))
        },
    )
    is Action.Link -> {
        // Sin enlace, la lectura del PC deja de ser verdad: se quita en vez de mostrarla congelada.
        val next = s.copy(
            link = action.status, retryInMs = action.retryInMs,
            telemetry = if (action.status == LinkStatus.OPEN) s.telemetry else null,
            media = if (action.status == LinkStatus.OPEN) s.media else null,
            game = if (action.status == LinkStatus.OPEN) s.game else null,
            pcOff = if (action.status == LinkStatus.OPEN) null else s.pcOff,
            pcNotes = s.pcNotes,
            freshNotes = if (action.status == LinkStatus.OPEN) s.freshNotes else emptySet(),
            notesKnown = action.status == LinkStatus.OPEN && s.notesKnown,
        )
        val open = next.lastStreaming()
        // Si se corta a mitad de una respuesta, se cierra lo que había llegado.
        if (action.status == LinkStatus.OPEN || open == null) next else next.replaceLast(open.copy(streaming = false))
    }
    is Action.Sent -> s.push(Role.USER, action.text)
    is Action.LocalError -> s.push(Role.ERROR, action.text).notify(action.text, ok = false)
    is Action.LocalNotice -> s.notify(action.text, action.ok, reminder = true) // un aviso que se lee con calma, sin cara de «hecho»
    is Action.ConfirmExpired -> if (s.pending?.nonce == action.nonce) s.copy(pending = null) else s
    is Action.NoticeExpired -> if (s.notice?.seq == action.seq) s.copy(notice = null) else s
    is Action.Telemetry -> s.copy(telemetry = action.data, telemetryAt = action.at)
    is Action.Media -> s.copy(media = action.media, mediaAt = action.at)
    is Action.Study -> s.copy(study = action.study, studyAt = action.at)
    is Action.Saved -> s.copy(savedAt = s.savedAt + (action.type to action.at))
    is Action.Queued -> s.copy(queued = action.count)
    is Action.ExpenseOffline -> {
        val e = s.expenses ?: com.asistente.personal.net.ExpensesInfo()
        val by = (e.byCategory.toMap() + (action.category to (e.byCategory.toMap()[action.category] ?: 0.0) + action.amount))
            .toList().sortedByDescending { it.second }
        // Id negativo: aún no lo tiene el PC (no se puede borrar ni cambiar hasta que vuelva).
        val item = com.asistente.personal.net.ExpenseItem(
            -(s.queued + 1), action.amount, action.category, "", action.atSeconds, "telefono",
        )
        s.copy(expenses = e.copy(total = e.total + action.amount, week = e.week + action.amount, byCategory = by, recent = listOf(item) + e.recent))
    }
    is Action.Game -> s.copy(game = action.game, gameAt = action.at, recentGames = action.recent, steamAccount = action.account)
    is Action.Server -> when (val e = action.event) {
        is ServerEvent.Ready -> s.copy(assistant = e.assistant, model = e.model)
        is ServerEvent.Clips -> s.copy(clips = e.items)
        is ServerEvent.Wake -> s // lo guarda el controlador (para encender el PC con él apagado)
        is ServerEvent.History -> e.messages.fold(s.copy(messages = emptyList())) { acc, m ->
            when (m.role) {
                "user" -> acc.push(Role.USER, m.content)
                "assistant" -> acc.push(Role.ASSISTANT, m.content)
                else -> acc
            }
        }
        is ServerEvent.State -> s.copy(state = e.state)
        is ServerEvent.Transcript ->
            if (e.text.isNotEmpty()) s.push(Role.USER, e.text, meta = "voz · ${seconds(e.elapsedMs)}")
            else s.push(Role.NOTE, NOT_HEARD)
        is ServerEvent.Token -> {
            val open = s.lastStreaming()
            val next = if (open != null) s.replaceLast(open.copy(text = open.text + e.text))
            else s.push(Role.ASSISTANT, e.text, streaming = true)
            next.copy(tokenPulse = s.tokenPulse + 1)
        }
        is ServerEvent.Done -> {
            val open = s.lastStreaming()
            if (open != null) s.replaceLast(open.copy(text = e.text, streaming = false)) else s.push(Role.ASSISTANT, e.text)
        }
        is ServerEvent.Error -> s.push(Role.ERROR, e.message).notify(e.message, ok = false)
        is ServerEvent.Actions -> s.copy(actions = e.items)
        is ServerEvent.Confirm -> s.copy(pending = PendingConfirm(e.id, e.nonce, e.message, e.expiresIn))
        is ServerEvent.ActionResult -> {
            val power = s.actions.firstOrNull { it.id == e.id }?.power.orEmpty()
            val pcOff = when {
                !e.ok -> s.pcOff
                power in setOf("shutdown", "restart", "sleep") -> power
                power == "cancel" -> null
                else -> s.pcOff
            }
            s.copy(pending = null, pcOff = pcOff).notify(e.message, e.ok)
        }
        is ServerEvent.Voices -> s.copy(voices = e.items, voice = e.current)
        // La voz la gestiona el reproductor; el estado de la pantalla no cambia.
        is ServerEvent.Audio, ServerEvent.AudioEnd -> s
        is ServerEvent.Reminder -> s.push(Role.NOTE, e.text).notify(e.text, ok = true, reminder = true)
        // Llega sin hora local; AssistantController la reenvía como Action.Telemetry con la hora.
        is ServerEvent.Stats -> s.copy(telemetry = e.telemetry)
        is ServerEvent.Media -> s.copy(media = e.media)
        is ServerEvent.Game -> s.copy(game = e.game, recentGames = e.recent, steamAccount = e.account)
        is ServerEvent.MusicSpectrum -> s // idem: lo lee la onda del controlador, sin recomponer
        is ServerEvent.MusicLevel -> s // el volumen no toca el estado (llega 20 veces por segundo): lo lee la onda del controlador
        is ServerEvent.Notifications -> {
            val old = s.pcNotes.map { it.id }.toSet()
            val arrived = if (s.notesKnown) e.items.map { it.id }.filter { it !in old } else emptyList()
            val alive = e.items.map { it.id }.toSet()
            s.copy(pcNotes = e.items, freshNotes = (s.freshNotes intersect alive) + arrived, notesKnown = true)
        }
        // La contesta el puente con el PC de la IA del teléfono; la pantalla no cambia.
        is ServerEvent.PhoneReply -> s
        is ServerEvent.PhoneChatReply -> s
        is ServerEvent.CameraState -> s.copy(camera = CameraInfo(e.available, e.on, e.facing, torch = e.torch, zoom = e.zoom))
        is ServerEvent.Heard -> s
        is ServerEvent.DeskState -> s.copy(desk = e.desk)
        is ServerEvent.Tasks -> s.copy(tasks = e.items)
        is ServerEvent.Streak -> s.copy(streak = e.streak)
        is ServerEvent.Expenses -> s.copy(expenses = e.expenses)
        is ServerEvent.Study -> s // llega como Action.Study (con la hora de llegada, para la cuenta atrás)
        // La atiende AssistantController (pasa a dormir); la pantalla no cambia por sí sola.
        is ServerEvent.Sleep -> s
        // La pantalla del coche la guarda AssistantController (la usa el servicio de Android Auto).
        is ServerEvent.CarLayout -> s
        // Las órdenes de la app del PC las ejecuta AssistantController.
        is ServerEvent.PhoneControl -> s
    }
}
