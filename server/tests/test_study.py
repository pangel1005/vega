"""Modo estudio: el Pomodoro, lo estudiado por materia, la llama de estudio y la voz."""

from __future__ import annotations

import asyncio
from datetime import datetime, timedelta
from typing import Any

from server.core.hub import Hub
from server.memory.personal import PersonalMemory
from server.memory.store import ConversationStore
from server.skills.router import SkillRouter
from server.skills.study import FOCUS_MIN, LONG_BREAK_MIN, NO_COURSE, StudyCoach, handle, match_course
from server.ws.protocol import StudyEvent

START = datetime(2026, 12, 5, 16, 0)


class Clock:
    def __init__(self) -> None:
        self.now = START

    def __call__(self) -> datetime:
        return self.now

    def ahead(self, minutes: float) -> None:
        self.now += timedelta(minutes=minutes)


def coach() -> tuple[StudyCoach, PersonalMemory, Clock, list[bool]]:
    store = ConversationStore(":memory:")
    memory = PersonalMemory(store)
    clock = Clock()
    quiet: list[bool] = []
    return StudyCoach(store, memory, now=clock, quiet=quiet.append), memory, clock, quiet


def test_a_focus_block_then_a_break_is_logged_by_course() -> None:
    c, memory, clock, quiet = coach()
    c.start("Cálculo I")
    assert c.state.phase == "focus" and c.seconds_left() == FOCUS_MIN * 60 and quiet == [True]
    timers = [r for r in memory.pending() if r.kind == "timer"]
    assert len(timers) == 1 and "Cálculo I" in timers[0].text and "descanso de 5" in timers[0].text
    clock.ahead(FOCUS_MIN)
    assert c.tick() is True
    assert c.state.phase == "break" and c.state.round == 1
    s = c.summary()
    assert s.today_min == FOCUS_MIN and s.by_course == [("Cálculo I", FOCUS_MIN)]
    assert s.flame is not None and s.flame.today  # 25 min encienden la llama de estudio
    clock.ahead(5)
    assert c.tick() is True and c.state.phase == "focus"
    assert c.tick() is False  # nada cambia hasta que acabe


def test_every_fourth_block_gets_a_long_break() -> None:
    c, _, clock, _ = coach()
    c.start("Redes")
    for _ in range(4):
        clock.ahead(FOCUS_MIN)
        c.tick()
        if c.state.round < 4:
            clock.ahead(5)
            c.tick()
    assert c.state.phase == "break" and c.state.length_s == LONG_BREAK_MIN * 60


def test_pause_resume_skip_and_stop_count_only_what_was_studied() -> None:
    c, memory, clock, quiet = coach()
    c.start("")
    assert c.state.course == NO_COURSE
    clock.ahead(10)
    assert c.pause() and c.state.phase == "paused"
    assert not [r for r in memory.pending() if r.kind == "timer"]  # en pausa no suena nada
    clock.ahead(30)  # el tiempo en pausa no cuenta
    assert c.resume() and c.state.phase == "focus" and c.seconds_left() == 15 * 60
    clock.ahead(5)
    assert c.stop() == 15  # 10 + 5 minutos del bloque a medias
    assert c.state.phase == "idle" and quiet == [True, False]
    assert c.summary().today_min == 15
    assert c.stop() == 0 and not c.pause() and not c.resume() and not c.skip()


def test_skipping_a_block_does_not_count_it() -> None:
    c, _, _, _ = coach()
    c.start("Física")
    assert c.skip() and c.state.phase == "break" and c.state.round == 0
    assert c.summary().today_min == 0


def test_voice_commands() -> None:
    c, _, clock, _ = coach()
    courses = ["Cálculo I", "Redes"]
    assert "Empezamos: 25 minutos de Cálculo I" in (
        handle(c, "vamos a estudiar calculo", lambda: courses) or ""
    )
    assert handle(c, "pausa el estudio") == "Estudio en pausa."
    assert handle(c, "sigue el estudio") == "Seguimos."
    clock.ahead(FOCUS_MIN)
    c.tick()
    answer = handle(c, "cuanto he estudiado hoy") or ""
    assert "Hoy llevas 25 minutos" in answer and "Cálculo I" in answer
    assert (handle(c, "termina el estudio") or "").startswith("Hecho, terminamos.")
    assert handle(c, "termina el estudio") == "No estabas estudiando."
    assert handle(c, "qué hora es") is None
    assert match_course("redes", courses) == "Redes" and match_course("historia", courses) == "Historia"


def test_the_router_starts_study_mode() -> None:
    c, memory, _, _ = coach()
    router = SkillRouter(memory)
    router.attach_study(c, lambda: ["Cálculo I"])
    reply = router.handle("Vega, modo estudio")
    assert reply is not None and reply.text.startswith("Empezamos") and c.state.phase == "focus"


def test_the_hub_sends_the_study_state_to_the_phone() -> None:
    c, memory, clock, _ = coach()
    hub = Hub(memory, study=c, courses=lambda: ["Cálculo I"], now=clock)
    sent: list[Any] = []

    class Phone:
        async def send_event(self, event: Any) -> None:
            sent.append(event)

        def __getattr__(self, name: str) -> Any:
            async def nothing(*_: Any, **__: Any) -> None: ...

            return nothing

    hub.add(Phone(), "phone")

    async def go() -> None:
        await hub.study("start", "Cálculo I", 25, 5)
        await hub.send_study()  # sin cambios: no repite
        clock.ahead(FOCUS_MIN)
        await hub.send_study()  # terminó el bloque: manda el descanso

    asyncio.run(go())
    events = [e for e in sent if isinstance(e, StudyEvent)]
    assert [e.phase for e in events] == ["focus", "break"]
    assert events[0].courses == ["Cálculo I"] and events[1].today_min == FOCUS_MIN
