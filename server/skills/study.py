"""Modo estudio: un Pomodoro que lleva el PC, con el tiempo de estudio por materia y su propia llama.

- El temporizador vive en el PC: la voz («Vega, vamos a estudiar Cálculo»), la pantalla «Estudio» del
  teléfono y el resumen ven el mismo reloj, aunque el teléfono se desconecte un momento.
- Bloques de enfoque (25 min por defecto) y descansos (5 min; uno largo de 15 cada 4 bloques). Cada bloque de
  enfoque terminado se guarda con su materia (las de Moodle) en la tabla `study`.
- Los avisos de voz («¡Tiempo! Terminó el bloque de estudio de Cálculo: toca descanso de 5 minutos») son
  temporizadores normales de Vega: suenan en el teléfono con cualquier IA, y por Telegram si no está.
- Mientras estudias, Discord se silencia (y vuelve como estaba al parar).
- La llama de estudio se enciende los días con al menos 25 minutos; aguanta 2 días de descanso, como la del
  gimnasio.
"""

from __future__ import annotations

import re
import threading
from collections.abc import Callable
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta

from server.memory.personal import PersonalMemory
from server.memory.store import ConversationStore
from server.skills.streak import Streak, compute

FOCUS_MIN = 25
BREAK_MIN = 5
LONG_BREAK_MIN = 15
LONG_EVERY = 4  # un descanso largo cada 4 bloques
FLAME_MIN = 25  # minutos en un día para encender la llama de estudio
NO_COURSE = "Sin materia"


@dataclass
class StudyState:
    phase: str = "idle"  # idle · focus · break · paused
    course: str = ""
    ends_at: datetime | None = None
    length_s: int = 0  # duración de la fase actual
    left_s: int = 0  # lo que quedaba al pausar
    paused_from: str = ""  # la fase que se pausó
    round: int = 0  # bloques de enfoque terminados en esta sesión
    focus_min: int = FOCUS_MIN
    break_min: int = BREAK_MIN
    started_at: datetime | None = None  # cuándo empezó el bloque de enfoque actual


@dataclass(frozen=True)
class StudySummary:
    today_min: int
    week_min: int
    by_course: list[tuple[str, int]] = field(default_factory=list)  # esta semana, de más a menos
    flame: Streak | None = None


class StudyCoach:
    def __init__(
        self,
        store: ConversationStore,
        memory: PersonalMemory | None = None,
        now: Callable[[], datetime] = datetime.now,
        quiet: Callable[[bool], None] | None = None,
    ) -> None:
        self._db = store
        self._memory = memory
        self._now = now
        self._quiet = quiet  # silencia Discord (True) o lo devuelve como estaba (False)
        self._lock = threading.Lock()
        self.state = StudyState()
        self._reminder: int | None = None
        self.version = 0  # sube con cada cambio: el centro de avisos sabe cuándo mandarlo al teléfono

    # --- Órdenes ---

    def start(self, course: str = "", focus_min: int = FOCUS_MIN, break_min: int = BREAK_MIN) -> None:
        with self._lock:
            s = self.state
            s.course = course.strip() or NO_COURSE
            s.focus_min, s.break_min = focus_min, break_min
            s.round = 0
            self._begin("focus", focus_min * 60)
        if self._quiet is not None:
            self._quiet(True)

    def pause(self) -> bool:
        with self._lock:
            s = self.state
            if s.phase not in ("focus", "break") or s.ends_at is None:
                return False
            s.left_s = max(0, int((s.ends_at - self._now()).total_seconds()))
            s.paused_from, s.phase, s.ends_at = s.phase, "paused", None
            self._cancel_reminder()
            self.version += 1
            return True

    def resume(self) -> bool:
        with self._lock:
            s = self.state
            if s.phase != "paused":
                return False
            phase, left = s.paused_from, s.left_s
            length = s.length_s
            self._begin(phase, left, keep_start=True)
            s.length_s = length
            return True

    def skip(self) -> bool:
        """Pasa a la fase siguiente ya (un bloque saltado no cuenta como estudiado)."""
        with self._lock:
            if self.state.phase not in ("focus", "break"):
                return False
            self._cancel_reminder()
            self._next(counted=False)
            return True

    def stop(self) -> int:
        """Termina la sesión. Devuelve los minutos estudiados en ella (cuenta el bloque a medias)."""
        with self._lock:
            s = self.state
            if s.phase == "idle":
                return 0
            partial = 0
            if s.started_at is not None and (s.phase == "focus" or s.paused_from == "focus"):
                partial = max(
                    0, (s.length_s - self.seconds_left()) // 60
                )  # el bloque a medias también cuenta
                if partial >= 1:
                    self._log(partial, s.course, s.started_at)
            total = s.round * s.focus_min + partial
            self._cancel_reminder()
            self.state = StudyState()
            self.version += 1
        if self._quiet is not None:
            self._quiet(False)
        return total

    def tick(self) -> bool:
        """Cada segundo: si la fase terminó, guarda el bloque y pasa a la siguiente. True si cambió."""
        with self._lock:
            s = self.state
            if s.phase not in ("focus", "break") or s.ends_at is None or self._now() < s.ends_at:
                return False
            self._reminder = None  # ya sonó
            self._next(counted=True)
            return True

    # --- Por dentro (con el candado tomado) ---

    def _begin(self, phase: str, seconds: int, keep_start: bool = False) -> None:
        s = self.state
        s.phase = phase
        s.length_s = seconds
        s.ends_at = self._now() + timedelta(seconds=seconds)
        if phase == "focus" and not keep_start:
            s.started_at = self._now()
        self._cancel_reminder()
        if self._memory is not None:
            text = (
                f"bloque de estudio de {s.course}: toca descanso de {self._break_len()} minutos"
                if phase == "focus"
                else f"descanso: a seguir con {s.course}"
            )
            self._reminder = self._memory.add_reminder("timer", text, s.ends_at)
        self.version += 1

    def _break_len(self) -> int:
        s = self.state
        return LONG_BREAK_MIN if (s.round + 1) % LONG_EVERY == 0 else s.break_min

    def _next(self, counted: bool) -> None:
        s = self.state
        if s.phase == "focus":
            if counted and s.started_at is not None:
                self._log(s.focus_min, s.course, s.started_at)
                s.round += 1
            long_break = s.round > 0 and s.round % LONG_EVERY == 0
            self._begin("break", (LONG_BREAK_MIN if long_break else s.break_min) * 60)
        else:
            self._begin("focus", s.focus_min * 60)

    def _cancel_reminder(self) -> None:
        if self._reminder is not None and self._memory is not None:
            self._memory.cancel_reminder(self._reminder)
        self._reminder = None

    def _log(self, minutes: int, course: str, started: datetime) -> None:
        self._db.execute(
            "INSERT INTO study (started_at, minutes, course) VALUES (?, ?, ?)",
            (started.isoformat(timespec="seconds"), minutes, course),
        )

    # --- Lecturas ---

    def summary(self) -> StudySummary:
        today = self._now().date()
        monday = today - timedelta(days=today.weekday())
        rows = self._db.query("SELECT started_at, minutes, course FROM study")
        per_day: dict[date, int] = {}
        week: dict[str, int] = {}
        today_min = week_min = 0
        for r in rows:
            try:
                day = datetime.fromisoformat(r["started_at"]).date()
            except ValueError:
                continue
            m = int(r["minutes"])
            per_day[day] = per_day.get(day, 0) + m
            if day == today:
                today_min += m
            if day >= monday:
                week_min += m
                week[r["course"]] = week.get(r["course"], 0) + m
        flame = compute([d for d, m in per_day.items() if m >= FLAME_MIN], today)
        ranked = sorted(week.items(), key=lambda kv: kv[1], reverse=True)
        return StudySummary(today_min, week_min, ranked, flame)

    def seconds_left(self) -> int:
        s = self.state
        if s.phase == "paused":
            return s.left_s
        if s.ends_at is None:
            return 0
        return max(0, int((s.ends_at - self._now()).total_seconds()))


# --- Por voz ---

_START = re.compile(
    r"\b(?:modo (?:de )?estudio|(?:vamos|voy) a estudiar|ponte a estudiar|quiero estudiar"
    r"|empieza(?:r)? a estudiar|pomodoro)\b(?: (?:de |el |la )?(?P<course>.+))?"
)
_PAUSE = re.compile(r"\b(?:pausa|para un momento) (?:el )?(?:estudio|pomodoro)\b")
_RESUME = re.compile(r"\b(?:sigue|continua|reanuda) (?:el )?(?:estudio|pomodoro)\b")
_STOP = re.compile(
    r"\b(?:termina|acaba|deja|para|cancela|sal del?) (?:el |de |mi )?"
    r"(?:estudio|estudiar|pomodoro|modo estudio)\b"
)
_ASK = re.compile(r"\bcuanto (?:he estudiado|llevo estudiando|estudie)\b|\b(?:mi )?racha de estudio\b")


def _minutes(n: int) -> str:
    if n < 60:
        return f"{n} minuto{'s' if n != 1 else ''}"
    h, m = divmod(n, 60)
    return f"{h} h" + (f" y {m} min" if m else "")


def match_course(said: str, courses: list[str]) -> str:
    """«cálculo» → «Cálculo I» si es una de tus materias de Moodle; si no, tal cual."""
    from server.core.text import normalize

    want = normalize(said)
    for c in courses:
        n = normalize(c)
        if want and (want in n or n in want):
            return c
    return said.strip().capitalize()


def handle(coach: StudyCoach, said: str, courses: Callable[[], list[str]] = list) -> str | None:
    if _STOP.search(said):
        total = coach.stop()
        if not total:
            return "No estabas estudiando."
        return f"Hecho, terminamos. Hoy llevas {_minutes(coach.summary().today_min)} de estudio."
    if _PAUSE.search(said):
        return "Estudio en pausa." if coach.pause() else "No hay estudio en marcha."
    if _RESUME.search(said):
        return "Seguimos." if coach.resume() else "No hay estudio en pausa."
    if _ASK.search(said):
        s = coach.summary()
        flame = s.flame
        racha = ""
        if flame and flame.count:
            racha = f" Tu racha de estudio: {flame.count} día{'s' if flame.count != 1 else ''}."
        top = f" Lo que más: {s.by_course[0][0]}." if s.by_course else ""
        return f"Hoy llevas {_minutes(s.today_min)} y esta semana {_minutes(s.week_min)}.{top}{racha}"
    m = _START.search(said)
    if m:
        course = match_course(m.group("course") or "", courses()) if m.group("course") else ""
        coach.start(course)
        what = f" de {coach.state.course}" if course else ""
        return f"Empezamos: {FOCUS_MIN} minutos{what}. Silencié Discord; te aviso al descanso."
    return None
