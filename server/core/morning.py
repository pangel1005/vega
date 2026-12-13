"""Los buenos días automáticos: a la hora y los días que elijas, Vega te cuenta tu día sin que se lo pidas.

Se programa hablando («dame los buenos días a las 7 y media entre semana», «no me des los buenos días») y se
guarda en data/morning.json. Si a esa hora el teléfono no está conectado, los da al conectarse, siempre que no
hayan pasado más de 3 horas (a mediodía ya no tiene sentido). Nunca dos veces el mismo día.
"""

from __future__ import annotations

import json
import logging
import re
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta
from pathlib import Path

log = logging.getLogger(__name__)

WINDOW = timedelta(hours=3)
EVERY_DAY = frozenset(range(7))
WEEKDAYS = frozenset(range(5))
WEEKEND = frozenset({5, 6})
_DAY_NAMES = ("lunes", "martes", "miercoles", "jueves", "viernes", "sabado", "domingo")


@dataclass(frozen=True)
class MorningPlan:
    at: time
    days: frozenset[int]


def days_from(said: str) -> frozenset[int] | None:
    """Días de un texto normalizado: «entre semana», «los sabados y domingos»… None si no los dice."""
    if re.search(r"\b(entre semana|de lunes a viernes|dias? (laborables?|de trabajo|de clase))\b", said):
        return WEEKDAYS
    if re.search(r"\bfines? de semana\b", said):
        return WEEKEND
    if re.search(r"\b(todos los dias|cada dia|cada manana|todas las mananas|a diario)\b", said):
        return EVERY_DAY
    named = frozenset(i for i, name in enumerate(_DAY_NAMES) if re.search(rf"\b{name}s?\b", said))
    return named or None


def describe_days(days: frozenset[int]) -> str:
    if days == EVERY_DAY:
        return "todos los días"
    if days == WEEKDAYS:
        return "de lunes a viernes"
    if days == WEEKEND:
        return "los fines de semana"
    names = [("miércoles" if i == 2 else "sábado" if i == 5 else _DAY_NAMES[i]) for i in sorted(days)]
    return "los " + (", ".join(names[:-1]) + " y " + names[-1] if len(names) > 1 else names[0])


def describe_time(at: time) -> str:
    return f"{at.hour}:{at.minute:02d}"


class Morning:
    def __init__(self, path: Path) -> None:
        self._path = path
        self._plan: MorningPlan | None = None
        self._last: date | None = None
        self._load()

    def _load(self) -> None:
        try:
            data = json.loads(self._path.read_text(encoding="utf-8"))
        except FileNotFoundError:
            return
        except (OSError, ValueError):
            log.warning("No pude leer %s: los buenos días automáticos quedan apagados", self._path.name)
            return
        try:
            if data.get("time"):
                hour, minute = (int(x) for x in str(data["time"]).split(":"))
                days = frozenset(int(d) for d in data.get("days", range(7)) if 0 <= int(d) <= 6) or EVERY_DAY
                self._plan = MorningPlan(time(hour, minute), days)
            if data.get("last"):
                self._last = date.fromisoformat(data["last"])
        except (TypeError, ValueError):
            log.warning("%s no se entiende: los buenos días automáticos quedan apagados", self._path.name)
            self._plan = None

    def _save(self) -> None:
        data = {
            "time": describe_time(self._plan.at) if self._plan else None,
            "days": sorted(self._plan.days) if self._plan else [],
            "last": self._last.isoformat() if self._last else None,
        }
        self._path.parent.mkdir(parents=True, exist_ok=True)
        self._path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")

    @property
    def plan(self) -> MorningPlan | None:
        return self._plan

    def set(self, at: time, days: frozenset[int], now: datetime) -> None:
        self._plan = MorningPlan(at.replace(second=0, microsecond=0), days)
        # Si se programa hoy para una hora ya pasada, no se dan ahora mismo: empieza mañana.
        if datetime.combine(now.date(), self._plan.at) <= now:
            self._last = now.date()
        self._save()

    def off(self) -> None:
        self._plan = None
        self._save()

    def due(self, now: datetime) -> bool:
        plan = self._plan
        if plan is None or now.weekday() not in plan.days or self._last == now.date():
            return False
        start = datetime.combine(now.date(), plan.at)
        return start <= now < start + WINDOW

    def mark(self, now: datetime) -> None:
        self._last = now.date()
        self._save()
