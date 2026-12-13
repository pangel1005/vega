"""Editar un botón desde el teléfono (manteniéndolo pulsado): nombre, color y confirmación, nada más."""

from __future__ import annotations

from pathlib import Path
from typing import Any

import pytest
from pydantic import ValidationError

from server.tests.fakes import FakeChat
from server.tests.test_actions import FakeExecutor
from server.tests.test_wake import TOKEN, desktop_session, until
from server.tools.actions import ActionConfigError, edit_action, load_actions
from server.ws.protocol import ActionEdit

FILE = """# Tus botones (comentario que no se debe perder)

[[action]]
id = "silenciar"
label = "Silenciar"
icon = "mute"
kind = "keys"
arg = "volume_mute"
say = ["silencia"]  # por voz

[[action]]
id = "apagar"
label = "Apagar PC"
kind = "power"
arg = "shutdown"
confirm = true
"""


def test_only_the_name_color_and_confirmation_change_and_comments_stay(tmp_path: Path) -> None:
    path = tmp_path / "actions.toml"
    path.write_text(FILE, encoding="utf-8")
    changed = edit_action("silenciar", label="Mute", color="teal", confirm=True, path=path)
    assert (changed.label, changed.color, changed.confirm, changed.arg) == (
        "Mute",
        "teal",
        True,
        "volume_mute",
    )
    text = path.read_text(encoding="utf-8")
    assert "comentario que no se debe perder" in text and "# por voz" in text
    edit_action("apagar", confirm=False, path=path)
    by_id = {a.id: a for a in load_actions(path)}
    assert by_id["apagar"].confirm is False and by_id["apagar"].label == "Apagar PC"


def test_a_bad_edit_is_not_saved(tmp_path: Path) -> None:
    path = tmp_path / "actions.toml"
    path.write_text(FILE, encoding="utf-8")
    with pytest.raises(ActionConfigError):
        edit_action("silenciar", label="x" * 30, path=path)  # más de 24 letras
    with pytest.raises(ActionConfigError):
        edit_action("no-existe", label="Hola", path=path)
    assert path.read_text(encoding="utf-8") == FILE and not path.with_suffix(".tmp").exists()


def test_the_phone_cannot_change_what_a_button_does() -> None:
    with pytest.raises(ValidationError):
        ActionEdit.model_validate({"type": "action_edit", "id": "silenciar", "arg": "calc.exe"})
    with pytest.raises(ValidationError):
        ActionEdit.model_validate({"type": "action_edit", "id": "silenciar", "kind": "launch"})


def test_editing_saves_and_hands_out_the_new_buttons(tmp_path: Path, monkeypatch: Any) -> None:
    import server.tools.actions as actions_mod
    import server.ws.routes as routes

    path = tmp_path / "actions.toml"
    path.write_text(FILE, encoding="utf-8")
    real_edit, real_load = actions_mod.edit_action, actions_mod.load_actions
    monkeypatch.setattr(routes, "edit_action", lambda *a, **k: real_edit(*a, **k, path=path))
    monkeypatch.setattr(routes, "load_actions", lambda: real_load(path))
    client, cm = desktop_session(FakeChat(), FakeExecutor())
    with cm as ws:
        ws.send_json({"type": "hello", "token": TOKEN, "role": "desktop"})
        for _ in range(4):
            ws.receive_json()
        ws.send_json({"type": "action_edit", "id": "silenciar", "label": "Mute", "color": "green"})
        events = until(ws, "action_result")
    items = next(e for e in reversed(events) if e["type"] == "actions")["items"]
    assert {"id": "silenciar", "label": "Mute", "color": "green"}.items() <= next(
        i for i in items if i["id"] == "silenciar"
    ).items()
    assert events[-1] == {
        "type": "action_result",
        "id": "silenciar",
        "ok": True,
        "message": "Guardado: «Mute».",
    }
