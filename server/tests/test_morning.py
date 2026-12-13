"""Los buenos días automáticos: se programan hablando y Vega los da sola a su hora, una vez al día."""

import asyncio
from datetime import datetime, time
from pathlib import Path

from server.core.hub import Hub
from server.core.morning import EVERY_DAY, WEEKDAYS, WEEKEND, Morning, days_from
from server.memory.personal import PersonalMemory
from server.memory.store import ConversationStore
from server.skills.router import SkillRouter

# Miércoles 28 de octubre de 2026.
WED = datetime(2026, 10, 28, 6, 0)


def mem() -> PersonalMemory:
    return PersonalMemory(ConversationStore(":memory:"))


def setup(tmp_path: Path, now: datetime = WED) -> tuple[Morning, SkillRouter]:
    morning = Morning(tmp_path / "morning.json")
    return morning, SkillRouter(mem(), now=lambda: now, morning=morning)


def test_se_programa_hablando(tmp_path: Path) -> None:
    morning, router = setup(tmp_path)
    reply = router.handle("Vega, dame los buenos días a las 7 y media entre semana")
    assert reply and reply.text.startswith("Hecho: te daré los buenos días a las 7:30, de lunes a viernes.")
    assert morning.plan and morning.plan.at == time(7, 30) and morning.plan.days == WEEKDAYS
    # Se guarda: al reiniciar el servidor sigue programado.
    again = Morning(tmp_path / "morning.json")
    assert again.plan == morning.plan


def test_sin_dias_es_todos_los_dias_y_se_puede_cambiar_la_hora(tmp_path: Path) -> None:
    morning, router = setup(tmp_path)
    router.handle("dime los buenos días a las 8")
    assert morning.plan and morning.plan.days == EVERY_DAY
    router.handle("dame los buenos días los fines de semana")  # cambia los días y conserva la hora
    assert morning.plan.at == time(8, 0) and morning.plan.days == WEEKEND


def test_pedirlos_a_secas_es_el_resumen_de_ahora(tmp_path: Path) -> None:
    morning, router = setup(tmp_path)
    reply = router.handle("Vega, dame los buenos días")
    assert reply and reply.text.startswith("Buenos días. Hoy es miércoles 28 de octubre.")
    assert morning.plan is None
    # Ni «buenos días, recuérdame algo a las 5» lo programa.
    router.handle("buenos días, recuérdame llamar a Ana a las 5")
    assert morning.plan is None


def test_preguntar_y_quitarlos(tmp_path: Path) -> None:
    morning, router = setup(tmp_path)
    reply = router.handle("¿a qué hora me das los buenos días?")
    assert reply and reply.text.startswith("No te los doy sola.")
    router.handle("dame los buenos días a las 7 entre semana")
    reply = router.handle("¿a qué hora me das los buenos días?")
    assert reply and reply.text == "Te doy los buenos días a las 7:00, de lunes a viernes."
    reply = router.handle("ya no me des los buenos días")
    assert reply and reply.text.startswith("Vale, ya no te daré los buenos días")
    assert morning.plan is None


def test_los_dias_se_entienden() -> None:
    assert days_from("de lunes a viernes") == WEEKDAYS
    assert days_from("los sabados y domingos") == WEEKEND
    assert days_from("cada manana") == EVERY_DAY
    assert days_from("los lunes y miercoles") == frozenset({0, 2})
    assert days_from("a las 7") is None


def test_toca_a_su_hora_una_vez_y_solo_los_dias_elegidos(tmp_path: Path) -> None:
    morning = Morning(tmp_path / "morning.json")
    morning.set(time(7, 30), WEEKDAYS, WED)
    assert not morning.due(WED.replace(hour=7, minute=29))
    assert morning.due(WED.replace(hour=7, minute=30))
    assert morning.due(WED.replace(hour=10, minute=29))  # el teléfono se conectó tarde: aún vale
    assert not morning.due(WED.replace(hour=10, minute=31))  # a mediodía ya no
    morning.mark(WED.replace(hour=7, minute=30))
    assert not morning.due(WED.replace(hour=7, minute=31))  # nunca dos veces el mismo día
    assert not morning.due(datetime(2026, 10, 31, 7, 30))  # sábado: no toca


def test_programarlo_tarde_no_los_da_ahora(tmp_path: Path) -> None:
    morning = Morning(tmp_path / "morning.json")
    morning.set(time(7, 0), EVERY_DAY, WED.replace(hour=9))
    assert not morning.due(WED.replace(hour=9, minute=1))
    assert morning.due(datetime(2026, 10, 29, 7, 0))


def test_un_archivo_roto_no_rompe_nada(tmp_path: Path) -> None:
    (tmp_path / "morning.json").write_text("{esto no es json", encoding="utf-8")
    assert Morning(tmp_path / "morning.json").plan is None


class Phone:
    def __init__(self) -> None:
        self.said: list[str] = []

    async def greet(self, text: str) -> None:
        self.said.append(text)


def test_el_centro_de_avisos_los_da_al_telefono(tmp_path: Path) -> None:
    clock = [WED.replace(hour=7, minute=0)]
    morning = Morning(tmp_path / "morning.json")
    morning.set(time(7, 30), WEEKDAYS, clock[0])
    hub = Hub(mem(), now=lambda: clock[0], morning=morning, briefing=lambda: "Buenos días. Hoy es miércoles.")
    phone = Phone()
    hub._clients.add(phone)  # type: ignore[arg-type]
    assert not asyncio.run(hub.send_morning())
    clock[0] = WED.replace(hour=7, minute=30)
    assert asyncio.run(hub.send_morning())
    assert not asyncio.run(hub.send_morning())
    assert phone.said == ["Buenos días. Hoy es miércoles."]
