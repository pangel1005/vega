"""Cómo se dicen los pendientes: los avisos de Moodle ya traen su hora y no se repite."""

from __future__ import annotations

from datetime import datetime

from server.skills.moodle import Task, alert_text
from server.skills.router import _pending_line


def test_a_moodle_alert_keeps_its_due_time_and_says_when_it_will_warn_without_a_stale_relative_part() -> None:
    due = datetime(2026, 12, 13, 23, 0)
    warn = datetime(2026, 12, 13, 22, 0)
    text = alert_text(Task(uid="1", title="Práctica 3", course="Redes", due=due), warn)
    assert "vence en 1 hora" in text  # así se guardó, pensado para decirlo a las 22:00
    line = _pending_line(text, warn, datetime(2026, 12, 13, 15, 24))
    assert line == "tu entrega «Práctica 3» de Redes vence hoy a las 23:00 (te aviso a las 22:00)"


def test_a_normal_reminder_still_ends_with_its_time() -> None:
    now = datetime(2026, 12, 13, 15, 0)
    assert _pending_line("llamar a mamá", datetime(2026, 12, 13, 18, 30), now) == "llamar a mamá a las 18:30"
