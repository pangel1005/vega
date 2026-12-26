"""Mensajes JSON del WebSocket `/ws`.

Cliente → servidor:
    {"type": "hello", "token": "...", "role": "phone|desktop"}  primer mensaje obligatorio;
                                         «desktop» (app del PC) ve lo que pasa en el teléfono y
                                         puede controlarlo, pero no habla ni escucha
    {"type": "chat", "text": "..."}
    {"type": "reset"}                    empieza una conversación nueva
    {"type": "listen_start"}             empieza a grabar; luego llegan mensajes BINARIOS
                                         con audio PCM16 mono a 16 kHz
    {"type": "listen_stop"}              fin de la grabación: transcribir y responder
    {"type": "listen_cancel"}            descarta la grabación
    {"type": "action", "id": "..."}      pulsa un botón del panel
    {"type": "action_confirm", "nonce": "..."}  confirma una acción sensible
    {"type": "wake_mode", "on": true}    escucha continua: el audio binario llega siempre
                                         y se atienden las frases que empiezan por el nombre
    {"type": "attention"}                (tocar el rostro) la próxima frase es una orden
    {"type": "set_voice", "voice": "..."}  cambia la voz (y la presenta)
    {"type": "notification_dismiss", "id": 123}  quita una notificación del PC (sin id: todas)
    {"type": "phone_command", "text": "..."}  (IA en el teléfono) una orden ya entendida:
                                         el PC prueba sus habilidades y botones, nunca el
                                         modelo; contesta con «phone_reply»
    {"type": "phone_chat", "text": "...", "history": [{"role", "content"}]}  (IA en el teléfono) charla libre:
                                         si el PC está libre (sin juego) la contesta su modelo grande;
                                         contesta con «phone_chat_reply». No guarda nada
    {"type": "camera", "on": true, "facing": "front|back"}  enciende o apaga la cámara del teléfono
                                         como cámara de Windows (scrcpy + OBS); «facing» es opcional
    {"type": "streak", "action": "get|light|out", "day": "2026-11-12"}  la racha del gimnasio: «light»
                                         enciende la llama de un día (hoy si no se dice), «out» la
                                         apaga; contesta con «streak»
    {"type": "tasks", "action": "get|done", "uid": "..."}  el tablero de Moodle: «done» marca una entrega como
                                         hecha (y anula sus avisos); contesta con «tasks»
    {"type": "desk", "action": "get|volume|mute|wallpaper|random|more|pause|play", "app": "discord",
     "level": 0.4, "muted": true, "id": "1001"}  la «Mesa» del teléfono: volumen por programa y fondo de
                                         pantalla; contesta con «desk_state»
    {"type": "memory_import", "facts": [...], "notes": [...], "reminders": [{"kind",
     "text", "due_at"}]}                 lo que el teléfono guardó sin PC
    {"type": "hear", "id": 7, "audio": "<PCM16 mono 16 kHz en base64>"}  (IA en el teléfono) una frase
                                         que el teléfono ya cortó: el PC la transcribe (más rápido que
                                         el teléfono) y contesta con «heard». No se guarda nada
    {"type": "say", "text": "..."}       (IA en el teléfono) el PC lo dice con su voz (Kokoro en
                                         el procesador): suena más natural que la del teléfono
    {"type": "phone_state", "brain": "pc|phone", "sleeping": false, "mic": true, "battery": 91,
     "charging": true, "touch": "soft", "version": 428883}
                                         (teléfono) su estado, para que lo vea la app del PC
    {"type": "phone_control", "command": "sleep|wake|brain_pc|brain_phone|mic_on|mic_off"}
                                         (app del PC) manda una orden al teléfono
    {"type": "reload_actions"}           vuelve a leer config/actions.toml y reparte los botones
    {"type": "reload_car"}               (app del PC) vuelve a leer config/car.toml y la reparte
    {"type": "sleep", "on": true}        botón de dormir: sin escuchar y sin modelo en la gráfica
                                         (con false se despierta)
    {"type": "maintenance", "op": "status|free_ram|disk_scan|disk_clean", "deep": false, "ids": []}
                                         (app del PC) liberar RAM o limpiar disco; responde con
                                         «maintenance_result» solo a quien lo pidió
    {"type": "brain", "where": "pc|phone"}  dónde piensa Vega: con «phone» el teléfono
                                         escucha y contesta solo, y el PC suelta el
                                         modelo de la gráfica (para jugar o trabajar)

Servidor → cliente:
    {"type": "ready", "assistant": "...", "model": "..."}
    {"type": "history", "messages": [{"role": "user|assistant", "content": "..."}]}
    {"type": "actions", "items": [{"id", "label", "jp", "icon", "color", "confirm"}]}
    {"type": "confirm", "nonce": "...", "id": "...", "message": "...", "expires_in": 10}
    {"type": "action_result", "id": "...", "ok": true, "message": "..."}
    {"type": "voices", "items": [{"id", "label"}], "current": "..."}
    {"type": "audio", "seq": 1, "rate": 22050, "text": "..."}  seguido de un mensaje
                                         BINARIO con la voz de esa frase (PCM16 mono)
    {"type": "audio_end"}                no hay más voz para esta respuesta
    {"type": "reminder", "kind": "reminder|timer", "text": "..."}  ha vencido un recordatorio
    {"type": "state", "state": "idle|listening|thinking|speaking|acting|error"}
    {"type": "transcript", "text": "...", "audio_seconds": 3.9, "elapsed_ms": 180}
    {"type": "token", "text": "..."}     trozo de la respuesta, en cuanto llega
    {"type": "done", "text": "..."}      respuesta completa
    {"type": "error", "message": "..."}  texto pensado para mostrarse al usuario
    {"type": "phone_state", "online": true, ...}  (app del PC) estado del teléfono; online=false
                                         si se desconectó
    {"type": "phone_control", "command": "..."}   (teléfono) orden de la app del PC
    {"type": "car_layout", "title": "Vega", "items": [{"id", "label", "kind", "arg"}]}
                                         las casillas de la pantalla de Vega en Android Auto
                                         (lista vacía: el teléfono usa la suya de serie)
    {"type": "maintenance_result", "op": "status|free_ram|disk_scan|disk_clean", "ok": true,
     "message": "...", "data": {...}}   (app del PC) respuesta a «maintenance»
    {"type": "sleep"}                    «Vega, duérmete»: el teléfono pasa a dormir
    {"type": "phone_reply", "handled": true, "text": "..."}  respuesta a «phone_command»
    {"type": "streak", "count": 5, "best": 9, "total": 40, "today": true, "rest": 0, "rest_left": 2,
     "alive": true, "heat": 1.0, "week": 3, "days": ["2026-11-10", ...]}  la racha del gimnasio (al conectar
                                         y cada vez que cambia)
    {"type": "tasks", "items": [{"uid", "title", "course", "due"}]}  las entregas de Moodle (pendientes y las
                                         vencidas hace poco sin marcar); «due»: segundos desde 1970. Se manda
                                         al conectar y cada vez que cambian
    {"type": "desk_state", "apps": [{"key", "label", "volume", "muted"}], "wallpaper": {"available",
     "current", "paused", "suggestions": [{"id", "title"}]}}  lo que enseña la «Mesa»
    {"type": "camera_state", "available": true, "on": false, "facing": "front"}  estado de la cámara
                                         (se manda al conectar y cada vez que cambia)
    {"type": "phone_chat_reply", "handled": true, "text": "..."}  respuesta a «phone_chat» (handled falso:
                                         el PC no puede ahora —juego abierto, modelo sin cargar—
                                         y contesta el teléfono)
    {"type": "heard", "id": 7, "ok": true, "text": "..."}  respuesta a «hear» (ok false: no se pudo
                                         transcribir y el teléfono usa su propio oído)
                                         (lo dice el teléfono con su voz)
    {"type": "notifications", "items": [{"id", "app", "title", "body", "at", "icon"}]}
    {"type": "music_spectrum", "bands": [0.1, 0.8, ...]}  (teléfono) cuánto suena cada banda de frecuencias
                                         de Spotify (24 números de 0 a 1, de graves a agudos), ~25 por segundo
    {"type": "music_level", "level": 0.42}  (teléfono) cuánto suena el PC ahora (0 a 1), unas 20 veces por
                                         segundo y solo mientras suena algo: la cara se mueve con la música
"""

from __future__ import annotations

from enum import StrEnum
from typing import Annotated, Any, Literal

from pydantic import BaseModel, ConfigDict, Field, TypeAdapter, model_validator


class State(StrEnum):
    IDLE = "idle"
    LISTENING = "listening"
    THINKING = "thinking"
    SPEAKING = "speaking"
    ACTING = "acting"
    ERROR = "error"


class _Msg(BaseModel):
    model_config = ConfigDict(extra="forbid", frozen=True)


# --- Cliente → servidor ---


class Hello(_Msg):
    type: Literal["hello"] = "hello"
    token: str = Field(max_length=200)
    role: Literal["phone", "desktop"] = "phone"


class ChatRequest(_Msg):
    type: Literal["chat"] = "chat"
    text: str = Field(min_length=1, max_length=4000)


class Reset(_Msg):
    type: Literal["reset"] = "reset"


class ListenStart(_Msg):
    type: Literal["listen_start"] = "listen_start"


class ListenStop(_Msg):
    type: Literal["listen_stop"] = "listen_stop"


class ListenCancel(_Msg):
    type: Literal["listen_cancel"] = "listen_cancel"


class ActionRequest(_Msg):
    type: Literal["action"] = "action"
    id: str = Field(max_length=40)


class ActionConfirm(_Msg):
    type: Literal["action_confirm"] = "action_confirm"
    nonce: str = Field(max_length=64)


class WakeMode(_Msg):
    type: Literal["wake_mode"] = "wake_mode"
    on: bool


class Attention(_Msg):
    type: Literal["attention"] = "attention"


class MediaControl(_Msg):
    """Pausa/continúa, siguiente o anterior en lo que suena en el PC; «seek» salta a `position` (segundos)."""

    type: Literal["media_control"] = "media_control"
    command: Literal["play_pause", "next", "previous", "seek"]
    position: float | None = Field(default=None, ge=0, le=86_400)

    @model_validator(mode="after")
    def _seek_needs_a_position(self) -> MediaControl:
        if self.command == "seek" and self.position is None:
            raise ValueError("«seek» necesita `position`")
        return self


class PlaybackDone(_Msg):
    """El teléfono terminó de reproducir la voz de la respuesta (el PC no lo sabe por sí solo)."""

    type: Literal["playback_done"] = "playback_done"


class PhoneCommand(_Msg):
    """IA en el teléfono: una orden ya transcrita. El PC solo usa habilidades y botones."""

    type: Literal["phone_command"] = "phone_command"
    text: str = Field(min_length=1, max_length=1000)


class CameraSet(_Msg):
    """Enciende o apaga la cámara del teléfono en el PC (y, si se da, elige trasera o frontal)."""

    type: Literal["camera"] = "camera"
    on: bool
    facing: Literal["front", "back"] | None = None
    # La linterna (solo la cámara trasera tiene) y el zoom (1 = sin zoom). None = como estaban.
    torch: bool | None = None
    zoom: float | None = Field(default=None, ge=1.0, le=8.0)


class StreakCommand(_Msg):
    """La llama del gimnasio: pide el estado, enciende un día o lo apaga (por si fue sin querer)."""

    type: Literal["streak"] = "streak"
    action: Literal["get", "light", "out"]
    day: str | None = Field(default=None, pattern=r"^\d{4}-\d{2}-\d{2}$")


class StudyCommand(_Msg):
    """Pantalla «Estudio» del teléfono: empezar (materia y minutos), pausar, seguir, saltar o terminar."""

    type: Literal["study"] = "study"
    action: Literal["get", "start", "pause", "resume", "skip", "stop"]
    course: str = Field(default="", max_length=120)
    focus_min: int = Field(default=25, ge=5, le=120)
    break_min: int = Field(default=5, ge=1, le=30)


class ClipCommand(_Msg):
    """Reproducir en el PC uno de tus clips (de la lista que mandó el PC)."""

    type: Literal["clip"] = "clip"
    id: str = Field(pattern=r"^[0-9a-f]{16}$")


class ExpensesCommand(_Msg):
    """La pantalla «Gastos» del teléfono: pedir el resumen, apuntar, confirmar uno del banco o borrar."""

    type: Literal["expenses"] = "expenses"
    action: Literal["get", "add", "confirm", "delete"]
    amount: float = Field(default=0, ge=0, le=10_000_000)
    category: str = Field(default="otros", max_length=30)
    note: str = Field(default="", max_length=80)
    id: int | None = None
    # Apuntado sin conexión (en la calle): cuándo se gastó (segundos desde 1970) y una marca del
    # teléfono para no apuntarlo dos veces si la cola se manda de nuevo.
    at: float | None = Field(default=None, gt=0)
    ref: str | None = Field(default=None, pattern=r"^tel:[0-9a-f-]{8,40}$")


class TasksCommand(_Msg):
    """El tablero de Moodle del teléfono: pide las entregas o marca una como hecha."""

    type: Literal["tasks"] = "tasks"
    action: Literal["get", "done"]
    uid: str | None = Field(default=None, min_length=1, max_length=300)

    @model_validator(mode="after")
    def _needs_its_data(self) -> TasksCommand:
        if self.action == "done" and self.uid is None:
            raise ValueError("«done» necesita «uid»")
        return self


class DeskCommand(_Msg):
    """La «Mesa» del teléfono: pide el estado o mueve el volumen de un programa o el fondo de pantalla."""

    type: Literal["desk"] = "desk"
    action: Literal["get", "volume", "mute", "wallpaper", "random", "more", "pause", "play"]
    app: str | None = Field(default=None, pattern=r"^[a-z0-9._-]{1,64}$")
    level: float | None = Field(default=None, ge=0.0, le=1.0)
    muted: bool | None = None
    id: str | None = Field(default=None, pattern=r"^\d{1,20}$")

    @model_validator(mode="after")
    def _needs_its_data(self) -> DeskCommand:
        if self.action == "volume" and (self.app is None or self.level is None):
            raise ValueError("«volume» necesita «app» y «level»")
        if self.action == "mute" and (self.app is None or self.muted is None):
            raise ValueError("«mute» necesita «app» y «muted»")
        if self.action == "wallpaper" and self.id is None:
            raise ValueError("«wallpaper» necesita «id»")
        return self


class ChatTurn(_Msg):
    role: Literal["user", "assistant"]
    content: str = Field(max_length=1000)


class PhoneChat(_Msg):
    """IA en el teléfono: una pregunta libre (que no es botón ni habilidad) para el modelo grande del PC."""

    type: Literal["phone_chat"] = "phone_chat"
    text: str = Field(min_length=1, max_length=1000)
    history: list[ChatTurn] = Field(default_factory=list, max_length=4)


# Una frase de voz dura como mucho 12 s en el teléfono (Segmenter): 12 s · 32 000 B/s en base64 son ~512 000
# caracteres. Se deja holgura y el límite real en segundos lo pone `speech.max_seconds`.
MAX_HEAR_CHARS = 2_000_000


class Hear(_Msg):
    """IA en el teléfono: una frase de voz (PCM16 mono 16 kHz, base64) que el PC debe transcribir."""

    type: Literal["hear"] = "hear"
    id: int
    audio: str = Field(min_length=1, max_length=MAX_HEAR_CHARS)


class ImportedReminder(_Msg):
    kind: Literal["reminder", "timer"]
    text: str = Field(max_length=500)
    due_at: str = Field(max_length=40)  # hora local, ISO (2026-10-24T18:30:00)


class MemoryImport(_Msg):
    """Lo que el teléfono guardó mientras pensaba sin el PC; aquí se suma a la memoria."""

    type: Literal["memory_import"] = "memory_import"
    facts: list[Annotated[str, Field(max_length=500)]] = Field(default_factory=list, max_length=200)
    notes: list[Annotated[str, Field(max_length=500)]] = Field(default_factory=list, max_length=200)
    reminders: list[ImportedReminder] = Field(default_factory=list, max_length=200)


class Say(_Msg):
    """El teléfono pide que el PC diga un texto con su voz (más natural que la del teléfono)."""

    type: Literal["say"] = "say"
    text: str = Field(min_length=1, max_length=2000)


class PhoneState(_Msg):
    """Estado del teléfono, para que la app del PC lo vea."""

    # Las versiones viejas de la app mandaban además «glass» y «face» (el estilo «Cristal» y el color de la
    # cara de LED, que ya no existen): se ignoran en vez de rechazar el mensaje entero.
    model_config = ConfigDict(extra="ignore", frozen=True)

    type: Literal["phone_state"] = "phone_state"
    brain: Literal["pc", "phone"] = "pc"
    sleeping: bool = False
    mic: bool = False
    battery: int = -1
    charging: bool = False
    touch: str = "soft"
    version: int = 0


PhoneCommandName = Literal[
    "sleep",
    "wake",
    "brain_pc",
    "brain_phone",
    "mic_on",
    "mic_off",
]


class PhoneControl(_Msg):
    """La app del PC manda una orden al teléfono."""

    type: Literal["phone_control"] = "phone_control"
    command: PhoneCommandName


class Announce(_Msg):
    """Un programa del PC (la app de escritorio o Claude por MCP) pide que Vega diga algo en el teléfono."""

    type: Literal["announce"] = "announce"
    text: str = Field(min_length=1, max_length=500)


class ActionEdit(_Msg):
    """Cambia un botón desde el teléfono (manteniéndolo pulsado). Solo lo que no cambia qué hace: el nombre,
    el color y si pide confirmación. Lo que hace (programa, teclas, web…) se edita en el PC."""

    type: Literal["action_edit"] = "action_edit"
    id: str = Field(pattern=r"^[a-z0-9-]{1,40}$")
    label: str | None = Field(default=None, min_length=1, max_length=24)
    color: Literal["orange", "red", "amber", "green", "teal"] | None = None
    confirm: bool | None = None


class ReloadActions(_Msg):
    """Vuelve a leer config/actions.toml (la app del PC lo edita) y reparte los botones."""

    type: Literal["reload_actions"] = "reload_actions"


class ReloadCar(_Msg):
    """Vuelve a leer config/car.toml (la app del PC lo edita) y reparte la pantalla del coche."""

    type: Literal["reload_car"] = "reload_car"


class MaintenanceRequest(_Msg):
    """(app del PC) Mantenimiento: estado de la RAM, liberarla, y buscar y limpiar el disco."""

    type: Literal["maintenance"] = "maintenance"
    op: Literal["status", "free_ram", "disk_scan", "disk_clean"]
    deep: bool = False  # free_ram: también reduce las demás aplicaciones y detiene Gradle/Kotlin
    ids: list[Annotated[str, Field(max_length=40)]] = Field(default_factory=list, max_length=10)  # disk_clean


class SleepMode(_Msg):
    """Botón de dormir del teléfono: el PC deja de escuchar y suelta el modelo de la gráfica."""

    type: Literal["sleep"] = "sleep"
    on: bool


class NotificationDismiss(_Msg):
    """Quita una notificación del centro de notificaciones del PC (sin `id`, todas)."""

    type: Literal["notification_dismiss"] = "notification_dismiss"
    id: int | None = None


class Brain(_Msg):
    """Dónde piensa Vega: en el PC (como siempre) o en el teléfono (el PC libera la gráfica)."""

    type: Literal["brain"] = "brain"
    where: Literal["pc", "phone"]


class SetVoice(_Msg):
    type: Literal["set_voice"] = "set_voice"
    voice: str = Field(max_length=80)


AnyClientMessage = (
    Hello
    | ChatRequest
    | Reset
    | ListenStart
    | ListenStop
    | ListenCancel
    | ActionRequest
    | ActionConfirm
    | WakeMode
    | Attention
    | SetVoice
    | PlaybackDone
    | MediaControl
    | Brain
    | NotificationDismiss
    | PhoneCommand
    | PhoneChat
    | CameraSet
    | DeskCommand
    | TasksCommand
    | StreakCommand
    | ClipCommand
    | StudyCommand
    | ExpensesCommand
    | Hear
    | MemoryImport
    | Say
    | SleepMode
    | PhoneState
    | PhoneControl
    | ReloadActions
    | ActionEdit
    | Announce
    | ReloadCar
    | MaintenanceRequest
)
ClientMessage = Annotated[AnyClientMessage, Field(discriminator="type")]
client_message: TypeAdapter[AnyClientMessage] = TypeAdapter(ClientMessage)


# --- Servidor → cliente ---


class Ready(_Msg):
    type: Literal["ready"] = "ready"
    assistant: str
    model: str


class WakeEvent(_Msg):
    """Cómo encender el PC por red: el teléfono lo guarda y, con el PC apagado, manda el paquete mágico."""

    type: Literal["wake"] = "wake"
    mac: str
    broadcast: str


class HistoryItem(_Msg):
    role: Literal["user", "assistant", "system"]
    content: str


class HistoryEvent(_Msg):
    type: Literal["history"] = "history"
    messages: list[HistoryItem]


class StateEvent(_Msg):
    type: Literal["state"] = "state"
    state: State


class TranscriptEvent(_Msg):
    type: Literal["transcript"] = "transcript"
    text: str
    audio_seconds: float
    elapsed_ms: int


class TokenEvent(_Msg):
    type: Literal["token"] = "token"
    text: str


class DoneEvent(_Msg):
    type: Literal["done"] = "done"
    text: str


class ErrorEvent(_Msg):
    type: Literal["error"] = "error"
    message: str


class ActionsEvent(_Msg):
    type: Literal["actions"] = "actions"
    items: list[dict[str, object]]


class ConfirmEvent(_Msg):
    type: Literal["confirm"] = "confirm"
    nonce: str
    id: str
    message: str
    expires_in: int


class ActionResultEvent(_Msg):
    type: Literal["action_result"] = "action_result"
    id: str
    ok: bool
    message: str


class VoicesEvent(_Msg):
    type: Literal["voices"] = "voices"
    items: list[dict[str, str]]
    current: str


class AudioEvent(_Msg):
    type: Literal["audio"] = "audio"
    seq: int
    rate: int
    text: str


class AudioEnd(_Msg):
    type: Literal["audio_end"] = "audio_end"


class ReminderEvent(_Msg):
    type: Literal["reminder"] = "reminder"
    kind: Literal["reminder", "timer"]
    text: str


class Upcoming(BaseModel):
    kind: Literal["reminder", "timer"]
    text: str
    due_in: int  # segundos que faltan (el teléfono hace la cuenta atrás entre lecturas)


class MusicLevelEvent(_Msg):
    """Volumen real de lo que suena por los altavoces del PC (pico de 0 a 1), solo mientras suena algo."""

    type: Literal["music_level"] = "music_level"
    level: float


class MusicSpectrumEvent(_Msg):
    """Cuánto suena cada banda de frecuencias de Spotify (de graves a agudos), solo mientras suena."""

    type: Literal["music_spectrum"] = "music_spectrum"
    bands: list[float]


class MediaEvent(_Msg):
    """Lo que suena en el PC (o `active = false` si nada). La carátula está en
    /app/media/art/<art>.jpg; la posición la avanza el teléfono mientras suena."""

    type: Literal["media"] = "media"
    active: bool
    app: str = ""
    title: str = ""
    artist: str = ""
    album: str = ""
    playing: bool = False
    position: float = 0.0
    duration: float = 0.0
    art: str = ""
    can_previous: bool = False
    can_next: bool = False


class GameNews(_Msg):
    title: str
    at: float  # segundos desde 1970 (UTC)


class RecentGameItem(_Msg):
    name: str
    art: str = ""
    hours: float | None = None
    last_played: float = 0.0  # segundos desde 1970 (UTC)


class GameStat(_Msg):
    label: str
    value: str


class MatchEvent(_Msg):
    """La partida en curso (League of Legends, Rocket League…). Con solo `hint`: qué falta para verla."""

    title: str = ""
    score: str = ""
    clock: float | None = None  # segundos de partida al mandarlo
    clock_step: int = 0  # +1 sube, −1 baja, 0 parado: el teléfono lo sigue contando
    stats: list[GameStat] = []
    feed: list[str] = []
    hint: str = ""
    colors: list[str] = []  # un color (#RRGGBB) por cada lado del marcador


class GameEvent(_Msg):
    """El juego al que se juega en el PC (o `active = false`). La carátula está en /app/games/art/<art>.jpg;
    los segundos de la sesión los sigue contando el teléfono desde `played`."""

    type: Literal["game"] = "game"
    active: bool
    key: str = ""
    name: str = ""
    source: str = ""
    played: float = 0.0  # segundos que lleva abierto, al mandarlo
    hours: float | None = None  # horas jugadas en total (según Steam)
    size_gb: float | None = None
    art: str = ""
    summary: str = ""
    genres: list[str] = []
    developer: str = ""
    released: str = ""
    rating: int | None = None
    tags: list[str] = []
    achievements: int | None = None  # logros que tiene el juego
    played_2w: float | None = None  # horas de las últimas dos semanas
    players: int | None = None  # gente jugando ahora mismo
    news: list[GameNews] = []
    ach_unlocked: int | None = None  # tus logros (solo con la cuenta de Steam conectada)
    ach_recent: list[str] = []
    friends: list[str] = []  # amigos que juegan a esto ahora (solo con cuenta)
    account: bool = False  # ¿hay una cuenta de Steam conectada?
    recent: list[RecentGameItem] = []  # los últimos juegos, para cuando no hay ninguno abierto
    match: MatchEvent | None = None  # la partida en curso, si el juego tiene una API local


class PhoneStateEvent(PhoneState):
    """Estado del teléfono para la app del PC; `online` es false si el teléfono no está conectado."""

    online: bool = True


class PhoneControlEvent(_Msg):
    """Orden de la app del PC para el teléfono."""

    type: Literal["phone_control"] = "phone_control"
    command: PhoneCommandName


class CarItemData(_Msg):
    id: str
    label: str
    kind: Literal["builtin", "action"]
    arg: str


class CarLayoutEvent(_Msg):
    """Las casillas de la pantalla de Vega en Android Auto."""

    type: Literal["car_layout"] = "car_layout"
    title: str = "Vega"
    items: list[CarItemData] = Field(default_factory=list)


class MaintenanceEvent(_Msg):
    """Respuesta a «maintenance» (solo a quien la pidió): `data` según `op`."""

    type: Literal["maintenance_result"] = "maintenance_result"
    op: str
    ok: bool = True
    message: str = ""
    data: dict[str, Any] = Field(default_factory=dict)


class SleepEvent(_Msg):
    """Alguien le dijo a Vega que se durmiera: el teléfono pasa a dormir."""

    type: Literal["sleep"] = "sleep"


class PhoneReplyEvent(_Msg):
    type: Literal["phone_reply"] = "phone_reply"
    handled: bool
    text: str = ""
    sleep: bool = False  # después de decirlo, el teléfono se duerme («buenas noches» → «no» a apagar)


class CameraStateEvent(_Msg):
    type: Literal["camera_state"] = "camera_state"
    available: bool
    on: bool
    facing: Literal["front", "back"] = "front"
    torch: bool = False
    zoom: float = 1.0


class ClipItem(BaseModel):
    id: str
    game: str
    at: float  # segundos desde 1970 (hora del PC)
    mb: int


class ClipsEvent(_Msg):
    """Tus últimos clips de NVIDIA (el más nuevo primero); la miniatura, en /app/clips/<id>.jpg."""

    type: Literal["clips"] = "clips"
    items: list[ClipItem]


class StreakEvent(_Msg):
    type: Literal["streak"] = "streak"
    count: int
    best: int
    total: int
    today: bool
    rest: int
    rest_left: int
    alive: bool
    heat: float
    week: int
    days: list[str] = Field(default_factory=list)


class StudyCourseInfo(_Msg):
    course: str
    minutes: int


class StudyEvent(_Msg):
    """El modo estudio: la fase y cuánto le queda, lo estudiado (hoy, semana, por materia) y la llama."""

    type: Literal["study"] = "study"
    phase: Literal["idle", "focus", "break", "paused"]
    course: str = ""
    left_s: int = 0
    length_s: int = 0
    round: int = 0
    focus_min: int = 25
    break_min: int = 5
    today_min: int = 0
    week_min: int = 0
    by_course: list[StudyCourseInfo] = Field(default_factory=list)
    streak: int = 0
    streak_today: bool = False
    courses: list[str] = Field(default_factory=list)  # las materias de Moodle, para elegir


class ExpenseItemInfo(_Msg):
    id: int
    amount: float
    category: str
    note: str = ""
    at: float  # segundos desde 1970
    source: str = "telefono"


class CategoryTotalInfo(_Msg):
    category: str
    amount: float


class ExpensesEvent(_Msg):
    """Gastos del mes (RD$): total, últimos 7 días, por categoría, por confirmar y los últimos."""

    type: Literal["expenses"] = "expenses"
    label: str
    total: float
    week: float
    by_category: list[CategoryTotalInfo] = Field(default_factory=list)
    pending: list[ExpenseItemInfo] = Field(default_factory=list)
    recent: list[ExpenseItemInfo] = Field(default_factory=list)
    categories: list[str] = Field(default_factory=list)


class TaskItemInfo(_Msg):
    uid: str
    title: str
    course: str = ""
    due: float  # segundos desde 1970


class TasksEvent(_Msg):
    type: Literal["tasks"] = "tasks"
    items: list[TaskItemInfo]


class DeskAppInfo(_Msg):
    key: str
    label: str
    volume: float
    muted: bool


class DeskWallpaperChoice(_Msg):
    id: str
    title: str


class DeskWallpaperInfo(_Msg):
    available: bool
    current: str = ""
    paused: bool = False
    suggestions: list[DeskWallpaperChoice] = Field(default_factory=list)


class DeskStateEvent(_Msg):
    type: Literal["desk_state"] = "desk_state"
    apps: list[DeskAppInfo]
    wallpaper: DeskWallpaperInfo


class PhoneChatReplyEvent(_Msg):
    type: Literal["phone_chat_reply"] = "phone_chat_reply"
    handled: bool
    text: str = ""


class HeardEvent(_Msg):
    """Lo que el PC entendió de una frase del teléfono. Sin texto y `ok` falso: que lo intente el teléfono."""

    type: Literal["heard"] = "heard"
    id: int
    ok: bool = True
    text: str = ""


class NotificationItem(_Msg):
    id: int
    app: str
    title: str
    body: str = ""
    at: float  # segundos desde 1970 (UTC)
    icon: str = ""  # /app/notifications/icon/<icon>.png
    photo: str = ""  # la foto de quien escribe (misma ruta que los iconos), si el aviso la trae


class NotificationsEvent(_Msg):
    """Las notificaciones del PC, de la más nueva a la más vieja (cuando cambian)."""

    type: Literal["notifications"] = "notifications"
    items: list[NotificationItem]


class TelemetryEvent(_Msg):
    """Cada pocos segundos: estado del PC y próximos avisos, para el panel del teléfono."""

    type: Literal["telemetry"] = "telemetry"
    cpu: int
    ram_used: float
    ram_total: float
    gpu_temp: int | None = None
    gpu_util: int | None = None
    vram_used: float | None = None
    vram_total: float | None = None
    upcoming: list[Upcoming] = []
    # Qué haces en el PC, para la cara de Vega: el tipo de programa que tienes delante
    # (code, browser, chat, video, work, files, locked, other; nunca su nombre ni el título)
    # y los segundos sin tocar teclado ni ratón.
    activity: str | None = None
    idle_s: int | None = None


ServerEvent = (
    Ready
    | HistoryEvent
    | StateEvent
    | TranscriptEvent
    | TokenEvent
    | DoneEvent
    | ErrorEvent
    | ActionsEvent
    | ConfirmEvent
    | ActionResultEvent
    | VoicesEvent
    | AudioEvent
    | AudioEnd
    | ReminderEvent
    | TelemetryEvent
    | MediaEvent
    | GameEvent
    | MusicLevelEvent
    | MusicSpectrumEvent
    | NotificationsEvent
    | PhoneReplyEvent
    | PhoneChatReplyEvent
    | CameraStateEvent
    | DeskStateEvent
    | TasksEvent
    | StreakEvent
    | ClipsEvent
    | StudyEvent
    | ExpensesEvent
    | HeardEvent
    | SleepEvent
    | PhoneStateEvent
    | PhoneControlEvent
    | CarLayoutEvent
    | MaintenanceEvent
    | WakeEvent
)
