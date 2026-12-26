"""Centro de avisos: lleva la cuenta de los clientes conectados, les entrega los
recordatorios cuando vencen y les manda la telemetría (estado del PC y próximos avisos)
para el panel del teléfono.

Un recordatorio solo se marca como entregado si había alguien conectado: si el
teléfono estaba desenchufado, se avisa en cuanto se vuelve a conectar.
"""

from __future__ import annotations

import asyncio
import logging
import time
from collections.abc import Awaitable, Callable
from datetime import date, datetime
from typing import Protocol

from server.core.morning import Morning
from server.device.activity import Activity
from server.device.clips import ClipShelf
from server.device.games import Game, GameWatcher
from server.device.match import Match
from server.device.media import Command, MediaWatcher, NowPlaying
from server.device.notifications import NotificationReader, PcNotification
from server.memory.personal import PersonalMemory, Reminder
from server.skills.expenses import CATEGORIES, Expense, ExpenseBook, is_bank
from server.skills.moodle import Task
from server.skills.status import PcSample, sample_pc
from server.skills.streak import GymLog
from server.skills.study import StudyCoach
from server.ws.protocol import (
    CategoryTotalInfo,
    ClipItem,
    ClipsEvent,
    ExpenseItemInfo,
    ExpensesEvent,
    GameEvent,
    GameNews,
    GameStat,
    MatchEvent,
    MediaEvent,
    MusicLevelEvent,
    MusicSpectrumEvent,
    NotificationItem,
    NotificationsEvent,
    PhoneControlEvent,
    PhoneState,
    PhoneStateEvent,
    RecentGameItem,
    ServerEvent,
    StreakEvent,
    StudyCourseInfo,
    StudyEvent,
    TaskItemInfo,
    TasksEvent,
    TelemetryEvent,
    Upcoming,
)

log = logging.getLogger(__name__)

CHECK_SECONDS = 1.0
TELEMETRY_EVERY = 2  # vueltas de CHECK_SECONDS entre lecturas del PC
UPCOMING_MAX = 3
LEVEL_SECONDS = 0.05  # el volumen de la música llega ~20 veces por segundo


class Listener(Protocol):
    async def announce(self, reminder: Reminder, late: bool) -> None: ...

    async def send_telemetry(self, event: TelemetryEvent) -> None: ...

    async def send_media(self, event: MediaEvent) -> None: ...

    async def send_notifications(self, event: NotificationsEvent) -> None: ...

    async def send_event(self, event: ServerEvent) -> None: ...

    async def send_actions(self) -> None: ...


def _steady(event: GameEvent) -> GameEvent:
    """El evento sin lo que avanza solo (sesión y reloj de la partida), para ver si cambió algo de verdad."""
    match = None if event.match is None else event.match.model_copy(update={"clock": None})
    return event.model_copy(update={"played": 0, "match": match})


class Hub:
    def __init__(
        self,
        memory: PersonalMemory,
        now: Callable[[], datetime] = datetime.now,
        sample: Callable[[], PcSample] = sample_pc,
        media: MediaWatcher | None = None,
        notifications: NotificationReader | None = None,
        level: Callable[[], float | None] | None = None,
        level_apps: tuple[str, ...] = ("spotify",),
        spectrum: Callable[[], list[float] | None] | None = None,
        games: GameWatcher | None = None,
        tasks: Callable[[], list[Task]] | None = None,
        task_done: Callable[[str], bool] | None = None,
        gym: GymLog | None = None,
        study: StudyCoach | None = None,
        courses: Callable[[], list[str]] | None = None,
        expenses: ExpenseBook | None = None,
        morning: Morning | None = None,
        briefing: Callable[[], str] | None = None,
        clips: ClipShelf | None = None,
        activity: Callable[[], Activity | None] | None = None,
    ) -> None:
        self._activity = activity  # qué tipo de programa tienes delante y cuánto llevas sin tocar nada
        self._clips = clips  # tus jugadas (clips de NVIDIA)
        self._clips_sent: ClipsEvent | None = None
        self._morning = morning  # los buenos días automáticos: a qué hora y qué días
        self._briefing = briefing  # el texto del resumen del día
        self._expenses = expenses  # los gastos (y los consumos que avisa el banco)
        self._expenses_sent: ExpensesEvent | None = None
        # Quien quiera enterarse de un consumo nuevo del banco (Telegram lo ofrece con botones).
        self.on_bank_expense: list[Callable[[Expense], Awaitable[None]]] = []
        self._study = study  # el modo estudio (Pomodoro)
        self._courses = courses  # las materias de Moodle, para elegir en la pantalla «Estudio»
        self._study_sent: StudyEvent | None = None
        self._study_ver = -1
        self._gym = gym  # la racha del gimnasio (la llama)
        self._streak_sent: StreakEvent | None = None
        self._tasks = tasks  # las entregas de Moodle que enseña el tablero del teléfono
        self._task_done = task_done
        self._tasks_sent: list[Task] | None = None  # None = aún no se mandó nada
        self._games = games
        self._game_sent: GameEvent | None = None
        self._game_known = False
        self._memory = memory
        self._level = level  # volumen real de la app que suena (0 a 1), o None si no se puede medir
        self._spectrum = spectrum  # bandas de frecuencia del audio de Spotify (o None si no se analiza)
        self._level_apps = (
            level_apps  # solo se mide si suena una de estas apps (Spotify, no el audio general)
        )
        self._now = now
        self._sample = sample
        self._media = media
        self._media_sent: NowPlaying | None = None
        self._media_known = False  # ¿ya se mandó algo (aunque sea «nada suena»)?
        self._notifications = notifications
        self._notes_sent: list[PcNotification] | None = None  # None = aún no se mandó nada
        self._clients: set[Listener] = set()
        self._roles: dict[Listener, str] = {}
        self._phone_state: PhoneState | None = None
        self._task: asyncio.Task[None] | None = None
        self._level_task: asyncio.Task[None] | None = None

    def add(self, client: Listener, role: str = "phone") -> None:
        self._clients.add(client)
        self._roles[client] = role
        self._media_known = False  # el que llega recibe lo que suena en la próxima vuelta
        self._game_known = False  # y el juego
        self._notes_sent = None  # y las notificaciones
        self._tasks_sent = None  # y las entregas
        self._clips_sent = None  # y tus clips
        self._streak_sent = None  # y la racha
        self._study_sent = None  # y el modo estudio
        self._expenses_sent = None  # y los gastos

    def remove(self, client: Listener) -> asyncio.Task[None] | None:
        """Quita un cliente. Si era el último teléfono, avisa a la app del PC de que se fue."""
        self._clients.discard(client)
        role = self._roles.pop(client, "phone")
        if role == "phone" and not self._with_role("phone"):
            self._phone_state = None
            return asyncio.ensure_future(self.broadcast("desktop", PhoneStateEvent(online=False)))
        return None

    def has_phone(self) -> bool:
        """¿Hay un teléfono conectado ahora mismo?"""
        return bool(self._with_role("phone"))

    def _with_role(self, role: str) -> list[Listener]:
        return [c for c in self._clients if self._roles.get(c, "phone") == role]

    async def broadcast(self, role: str, event: ServerEvent) -> None:
        """Manda un evento a todos los clientes de un tipo («phone» o «desktop»)."""
        for client in self._with_role(role):
            try:
                await client.send_event(event)
            except Exception:
                log.debug("No pude mandar un evento a un cliente", exc_info=True)

    async def broadcast_all(self, event: ServerEvent) -> None:
        for role in ("phone", "desktop"):
            await self.broadcast(role, event)

    async def mirror(self, event: ServerEvent) -> None:
        """Lo que pasa en el teléfono (oye, piensa, responde) se ve también en la app del PC."""
        await self.broadcast("desktop", event)

    async def set_phone_state(self, state: PhoneState) -> None:
        self._phone_state = state
        await self.broadcast("desktop", PhoneStateEvent(**state.model_dump(), online=True))

    async def send_phone_state(self, client: Listener) -> None:
        """A la app del PC que acaba de conectar: cómo está el teléfono ahora."""
        event = (
            PhoneStateEvent(**self._phone_state.model_dump(), online=True)
            if self._phone_state is not None
            else PhoneStateEvent(online=bool(self._with_role("phone")))
        )
        await client.send_event(event)

    async def control_phone(self, command: str) -> None:
        await self.broadcast("phone", PhoneControlEvent(command=command))  # type: ignore[arg-type]

    async def refresh_actions(self) -> None:
        for client in list(self._clients):
            try:
                await client.send_actions()
            except Exception:
                log.debug("No pude mandar los botones a un cliente", exc_info=True)

    async def deliver_due(self) -> int:
        """Entrega los recordatorios vencidos. Devuelve cuántos se entregaron."""
        if not self._clients:
            return 0
        now = self._now()
        due = await asyncio.to_thread(self._memory.due, now)
        for reminder in due:
            late = (now - reminder.due_at).total_seconds() > 60  # p. ej. el teléfono estaba desenchufado
            for client in list(self._clients):
                try:
                    await client.announce(reminder, late)
                except Exception:  # un cliente que se cae no debe impedir avisar a los demás
                    log.exception("No pude avisar a un cliente")
            await asyncio.to_thread(self._memory.mark_delivered, reminder.id)
            log.info(
                "Recordatorio %d entregado (%s)", reminder.id, reminder.kind
            )  # sin el texto: lo dijiste en voz alta
        return len(due)

    async def announce(self, text: str) -> bool:
        """Vega dice un texto en el teléfono (sale como aviso y en voz alta). False si no hay teléfono."""
        said = False
        for client in self._with_role("phone"):
            greet = getattr(client, "greet", None)
            if greet is None:
                continue
            try:
                await greet(text)
                said = True
            except Exception:
                log.exception("No pude decir el aviso en el teléfono")
        return said

    async def send_morning(self) -> bool:
        """Buenos días automáticos: a su hora, o al conectarse el teléfono poco después. True si se dieron."""
        if self._morning is None or self._briefing is None or not self._clients:
            return False
        now = self._now()
        if not self._morning.due(now):
            return False
        self._morning.mark(now)  # antes de hablar: si algo falla, no se repite cada segundo
        text = await asyncio.to_thread(self._briefing)
        for client in list(self._clients):
            greet = getattr(client, "greet", None)  # quien no sepa dar los buenos días, no los da
            if greet is None:
                continue
            try:
                await greet(text)
            except Exception:
                log.exception("No pude dar los buenos días a un cliente")
        log.info("Buenos días automáticos dados")
        return True

    def telemetry(self) -> TelemetryEvent:
        """Lee el PC y los próximos avisos (bloquea un poco: llamar en un hilo)."""
        pc = self._sample()
        act = self._activity() if self._activity is not None else None
        now = self._now()
        upcoming = [
            Upcoming(kind=r.kind, text=r.text, due_in=max(0, round((r.due_at - now).total_seconds())))
            for r in self._memory.pending()[:UPCOMING_MAX]
        ]
        return TelemetryEvent(
            cpu=pc.cpu,
            ram_used=round(pc.ram_used, 1),
            ram_total=round(pc.ram_total, 1),
            gpu_temp=pc.gpu_temp,
            gpu_util=pc.gpu_util,
            vram_used=None if pc.vram_used is None else round(pc.vram_used, 1),
            vram_total=None if pc.vram_total is None else round(pc.vram_total, 1),
            upcoming=upcoming,
            activity=None if act is None else act.kind,
            idle_s=None if act is None else act.idle,
        )

    async def send_telemetry(self) -> None:
        if not self._clients:
            return
        event = await asyncio.to_thread(self.telemetry)
        for client in list(self._clients):
            try:
                await client.send_telemetry(event)
            except Exception:
                log.debug("No pude mandar la telemetría a un cliente", exc_info=True)

    async def send_media(self) -> None:
        """Manda lo que suena si cambió (canción, pausa, carátula o un salto de posición)."""
        if self._media is None or not self._clients:
            return
        now = await self._media.snapshot()
        if self._media_known and (now.same_as(self._media_sent) if now else self._media_sent is None):
            return
        self._media_sent, self._media_known = now, True
        event = (
            MediaEvent(active=False)
            if now is None
            else MediaEvent(
                active=True,
                app=now.app,
                title=now.title,
                artist=now.artist,
                album=now.album,
                playing=now.playing,
                position=now.position,
                duration=now.duration,
                art=now.art_id,
                can_previous=now.can_previous,
                can_next=now.can_next,
            )
        )
        for client in list(self._clients):
            try:
                await client.send_media(event)
            except Exception:
                log.debug("No pude mandar lo que suena a un cliente", exc_info=True)

    def _read_game(self) -> tuple[Game | None, Match | None]:
        """El juego abierto y su partida en curso. Puede esperar a una API local: va en un hilo aparte."""
        assert self._games is not None
        game = self._games.current()
        return game, self._games.match(game)

    def _game_event(self, game: Game | None, found: Match | None = None) -> GameEvent:
        if self._games is None:
            return GameEvent(active=False)
        if game is None:
            recent = [
                RecentGameItem(
                    name=r.name,
                    art=r.art_id,
                    hours=None if r.hours is None else round(r.hours, 1),
                    last_played=r.last_played,
                )
                for r in self._games.recent()
            ]
            return GameEvent(active=False, recent=recent, account=self._games.account)
        info = self._games.info(game)
        live = self._games.live(game)
        ach = live.achievements
        return GameEvent(
            active=True,
            key=game.key,
            name=game.name,
            source=game.source,
            played=max(0.0, round(time.time() - game.started)),
            hours=None if game.hours is None else round(game.hours, 1),
            size_gb=game.size_gb,
            art=game.art_id,
            summary=info.summary if info else "",
            genres=list(info.genres) if info else [],
            developer=info.developer if info else "",
            released=info.released if info else "",
            rating=info.rating if info else None,
            tags=list(info.tags) if info else [],
            achievements=(ach.total if ach else info.achievements if info else None),
            played_2w=None if game.played_2w is None else round(game.played_2w, 1),
            players=live.players,
            news=[GameNews(title=n.title, at=n.at) for n in live.news],
            ach_unlocked=ach.unlocked if ach else None,
            ach_recent=list(ach.recent) if ach else [],
            friends=list(live.friends),
            account=self._games.account,
            match=None
            if found is None
            else MatchEvent(
                title=found.title,
                score=found.score,
                clock=found.clock,
                clock_step=found.clock_step,
                stats=[GameStat(label=k, value=v) for k, v in found.stats],
                feed=list(found.feed),
                hint=found.hint,
                colors=list(found.colors),
            ),
        )

    async def send_game(self) -> None:
        """Manda al teléfono el juego que se está jugando, cuando empieza, termina o llega su información."""
        if self._games is None or not self._with_role("phone"):
            return
        game, found = await asyncio.to_thread(self._read_game)
        event = self._game_event(game, found)
        previous = self._game_sent
        # La sesión y el reloj de la partida avanzan solos (el teléfono los cuenta): no son un cambio.
        if self._game_known and previous is not None and _steady(event) == _steady(previous):
            return
        self._game_sent, self._game_known = event, True
        await self.broadcast("phone", event)

    def game_art(self, art_id: str) -> bytes | None:
        return self._games.art(art_id) if self._games else None

    async def send_notifications(self) -> None:
        """Manda las notificaciones del PC si cambiaron (llega una, se lee o se descarta)."""
        if self._notifications is None or not self._clients:
            return
        items = await self._notifications.read()
        if items is None or items == self._notes_sent:
            return
        self._notes_sent = items
        await self._scan_bank(items)
        event = NotificationsEvent(
            items=[
                NotificationItem(
                    id=n.id, app=n.app, title=n.title, body=n.body, at=n.at, icon=n.icon, photo=n.photo
                )
                for n in items
            ]
        )
        for client in list(self._clients):
            try:
                await client.send_notifications(event)
            except Exception:
                log.debug("No pude mandar las notificaciones a un cliente", exc_info=True)

    async def _scan_bank(self, items: list[PcNotification]) -> None:
        """Avisos del Banco Popular (por Enlace Móvil) con un consumo: se apuntan pendientes de confirmar."""
        if self._expenses is None:
            return
        book = self._expenses
        found: list[Expense] = []
        for n in items:
            if not is_bank(n.app, n.title):
                continue
            hit = await asyncio.to_thread(book.from_bank, f"{n.title} {n.body}", f"n:{n.id}:{int(n.at)}")
            if hit is not None:
                found.append(hit)
        if not found:
            return
        log.info("Banco: %d consumo(s) nuevo(s) por confirmar", len(found))  # sin importes ni comercios
        await self.send_expenses(force=True)
        for hit in found:
            for listener in list(self.on_bank_expense):
                try:
                    await listener(hit)
                except Exception:
                    log.warning("No pude avisar de un consumo del banco", exc_info=True)

    def _expenses_event(self) -> ExpensesEvent:
        assert self._expenses is not None
        s = self._expenses.summary()

        def item(e: Expense) -> ExpenseItemInfo:
            return ExpenseItemInfo(
                id=e.id,
                amount=e.amount,
                category=e.category,
                note=e.note,
                at=e.at.timestamp(),
                source=e.source,
            )

        return ExpensesEvent(
            label=s.label, total=s.total, week=s.week,
            by_category=[CategoryTotalInfo(category=c, amount=a) for c, a in s.by_category],
            pending=[item(e) for e in s.pending], recent=[item(e) for e in s.recent],
            categories=list(CATEGORIES),
        )  # fmt: skip

    async def send_expenses(self, force: bool = False) -> None:
        if self._expenses is None or not self._with_role("phone"):
            return
        event = await asyncio.to_thread(self._expenses_event)
        if not force and event == self._expenses_sent:
            return
        self._expenses_sent = event
        await self.broadcast("phone", event)

    async def expenses(
        self,
        action: str,
        amount: float = 0,
        category: str = "otros",
        note: str = "",
        expense_id: int | None = None,
        at: float | None = None,
        ref: str | None = None,
    ) -> None:
        """Lo que pide la pantalla «Gastos» del teléfono. Lo apuntado sin conexión llega con su hora (`at`) y
        una marca (`ref`): si esa marca ya está, no se apunta otra vez."""
        book = self._expenses
        if book is not None:
            if action == "add" and amount > 0:
                await asyncio.to_thread(book.add_from_phone, amount, category, note, at, ref)
            elif action == "confirm" and expense_id is not None:
                await asyncio.to_thread(
                    book.confirm, expense_id, category if category in CATEGORIES else None
                )
            elif action == "delete" and expense_id is not None:
                await asyncio.to_thread(book.delete, expense_id)
        await self.send_expenses(force=True)

    @staticmethod
    def _tasks_event(items: list[Task]) -> TasksEvent:
        return TasksEvent(
            items=[
                TaskItemInfo(uid=t.uid, title=t.title, course=t.course, due=t.due.timestamp()) for t in items
            ]
        )

    async def send_tasks(self, force: bool = False) -> None:
        """Manda al teléfono las entregas de Moodle si cambiaron (o siempre, con `force`)."""
        if self._tasks is None or not self._with_role("phone"):
            return
        items = await asyncio.to_thread(self._tasks)
        if not force and items == self._tasks_sent:
            return
        self._tasks_sent = items
        await self.broadcast("phone", self._tasks_event(items))

    def _streak_event(self) -> StreakEvent:
        assert self._gym is not None
        s = self._gym.state()
        return StreakEvent(
            count=s.count, best=s.best, total=s.total, today=s.today, rest=s.rest, rest_left=s.rest_left,
            alive=s.alive, heat=round(s.heat, 2), week=s.week, days=s.days,
        )  # fmt: skip

    async def send_streak(self, force: bool = False) -> None:
        """Manda al teléfono la racha del gimnasio si cambió (también cambia sola al pasar el día)."""
        if self._gym is None or not self._with_role("phone"):
            return
        event = await asyncio.to_thread(self._streak_event)
        if not force and event == self._streak_sent:
            return
        self._streak_sent = event
        await self.broadcast("phone", event)

    def _clips_event(self) -> ClipsEvent:
        assert self._clips is not None
        return ClipsEvent(
            items=[
                ClipItem(id=c.id, game=c.game, at=c.at.timestamp(), mb=round(c.size / 1_000_000))
                for c in self._clips.clips()
            ]
        )

    async def send_clips(self, force: bool = False) -> None:
        """Manda al teléfono la lista de clips si cambió (la carpeta se mira como mucho cada 30 s)."""
        if self._clips is None or not self._with_role("phone"):
            return
        event = await asyncio.to_thread(self._clips_event)
        if not force and event == self._clips_sent:
            return
        self._clips_sent = event
        await self.broadcast("phone", event)

    def clip_thumb(self, clip: str) -> bytes | None:
        return self._clips.thumb(clip) if self._clips is not None else None

    async def play_clip(self, clip: str) -> bool:
        return self._clips is not None and await asyncio.to_thread(self._clips.play, clip)

    async def streak(self, action: str, day: str | None = None) -> None:
        """Lo que pide la hoja «Racha» del teléfono: encender o apagar un día (hoy si no se dice)."""
        if self._gym is not None and action in ("light", "out"):
            gym = self._gym
            when = date.fromisoformat(day) if day else None
            await asyncio.to_thread(gym.light if action == "light" else gym.put_out, when)
        await self.send_streak(force=True)

    def _study_event(self) -> StudyEvent:
        assert self._study is not None
        coach, s = self._study, self._study.state
        summary = coach.summary()
        flame = summary.flame
        return StudyEvent(
            phase=s.phase, course=s.course, left_s=coach.seconds_left(),  # type: ignore[arg-type]
            length_s=s.length_s, round=s.round, focus_min=s.focus_min, break_min=s.break_min,
            today_min=summary.today_min, week_min=summary.week_min,
            by_course=[StudyCourseInfo(course=c, minutes=m) for c, m in summary.by_course[:6]],
            streak=flame.count if flame else 0, streak_today=bool(flame and flame.today),
            courses=self._courses() if self._courses is not None else [],
        )  # fmt: skip

    async def send_study(self, force: bool = False) -> None:
        """Manda el modo estudio al teléfono cuando cambia de fase (la cuenta atrás la lleva el teléfono)."""
        if self._study is None or not self._with_role("phone"):
            return
        changed = await asyncio.to_thread(self._study.tick)
        if (
            not force
            and not changed
            and self._study_sent is not None
            and self._study.version == self._study_ver
        ):
            return
        self._study_ver = self._study.version
        event = await asyncio.to_thread(self._study_event)
        self._study_sent = event
        await self.broadcast("phone", event)

    async def study(self, action: str, course: str = "", focus_min: int = 25, break_min: int = 5) -> None:
        """Lo que pide la pantalla «Estudio» del teléfono."""
        coach = self._study
        if coach is not None:
            if action == "start":
                await asyncio.to_thread(coach.start, course, focus_min, break_min)
            elif action in ("pause", "resume", "skip", "stop"):
                await asyncio.to_thread(getattr(coach, action))
        await self.send_study(force=True)

    async def task_done(self, uid: str) -> None:
        """El tablero del teléfono marcó una entrega como hecha: se anulan sus avisos y se manda lo nuevo."""
        if self._task_done is not None and await asyncio.to_thread(self._task_done, uid):
            await self.send_tasks(force=True)

    async def dismiss_notification(self, notification_id: int | None) -> None:
        if self._notifications is not None and await self._notifications.dismiss(notification_id):
            await self.send_notifications()

    def latest_notifications(self) -> list[PcNotification]:
        """Las últimas notificaciones leídas del PC (para «¿qué notificaciones tengo?»)."""
        return list(self._notes_sent or [])

    def notification_icon(self, icon_id: str) -> bytes | None:
        return self._notifications.icon(icon_id) if self._notifications else None

    async def media_control(self, command: Command, position: float | None = None) -> None:
        if self._media is not None and await self._media.control(command, position):
            self._media_known = False  # que el teléfono vea el cambio enseguida
            await asyncio.sleep(0.3)  # la app tarda un instante en reflejarlo
            await self.send_media()

    def media_art(self, art_id: str) -> bytes | None:
        return self._media.art(art_id) if self._media else None

    def start(self) -> None:
        if self._task is None:
            self._task = asyncio.create_task(self._loop())
        if self._level_task is None and (self._level is not None or self._spectrum is not None):
            self._level_task = asyncio.create_task(self._level_loop())

    async def stop(self) -> None:
        if self._task is not None:
            self._task.cancel()
        if self._level_task is not None:
            self._level_task.cancel()

    async def send_level(self) -> bool:
        """Manda el volumen de la música al teléfono, si suena algo; devuelve si mandó algo."""
        sent = self._media_sent
        playing = sent is not None and sent.playing and any(a in sent.app.lower() for a in self._level_apps)
        if self._level is None or not playing or not self._with_role("phone"):
            return False
        level = self._level()
        if level is None:
            return False
        await self.broadcast("phone", MusicLevelEvent(level=round(level, 3)))
        return True

    async def send_spectrum(self) -> bool:
        """Manda al teléfono las bandas de frecuencia de la música de Spotify; devuelve si mandó algo."""
        sent = self._media_sent
        playing = sent is not None and sent.playing and any(a in sent.app.lower() for a in self._level_apps)
        if self._spectrum is None or not playing or not self._with_role("phone"):
            return False
        bands = self._spectrum()
        if bands is None:
            return False
        await self.broadcast("phone", MusicSpectrumEvent(bands=bands))
        return True

    async def send_music(self) -> bool:
        """Manda al teléfono el volumen y el espectro de Spotify.

        El espectro solo si Spotify tiene audio real en este PC: si suena por otro dispositivo, la captura
        daría silencio y las barras se quedarían planas (engañosas).
        """
        level = await self.send_level()
        if self._level is not None and not level:
            return False
        return await self.send_spectrum() or level

    async def _level_loop(self) -> None:
        while True:
            try:
                sent = await self.send_music()
            except Exception:
                log.exception("Fallo al medir la música")
                sent = False
            await asyncio.sleep(LEVEL_SECONDS if sent else 0.5)

    async def _loop(self) -> None:
        tick = 0
        while True:
            try:
                await self.deliver_due()
            except Exception:
                log.exception("Fallo al revisar recordatorios")
            try:
                await self.send_morning()
            except Exception:
                log.exception("Fallo en los buenos días")
            try:
                await self.send_media()
            except Exception:
                log.exception("Fallo al leer lo que suena")
            try:
                await self.send_game()
            except Exception:
                log.exception("Fallo al leer el juego")
            try:
                await self.send_tasks()
            except Exception:
                log.exception("Fallo al leer las entregas")
            try:
                await self.send_streak()
            except Exception:
                log.exception("Fallo al leer la racha")
            try:
                await self.send_clips()
            except Exception:
                log.exception("Fallo al leer los clips")
            try:
                await self.send_study()
            except Exception:
                log.exception("Fallo en el modo estudio")
            try:
                await self.send_expenses()
            except Exception:
                log.exception("Fallo en los gastos")
            if tick % TELEMETRY_EVERY == 0:
                try:
                    await self.send_telemetry()
                except Exception:
                    log.exception("Fallo al leer la telemetría")
            else:  # en las vueltas sin telemetría, para repartir el trabajo
                try:
                    await self.send_notifications()
                except Exception:
                    log.exception("Fallo al leer las notificaciones")
            tick += 1
            await asyncio.sleep(CHECK_SECONDS)
