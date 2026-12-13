"""Vega como servidor MCP (tools/vega_mcp.py) y el aviso «announce» que usa para hablar en el teléfono."""

import asyncio
from typing import Any

import pytest
from fastapi.testclient import TestClient

from server.app import create_app
from server.core.hub import Hub
from server.memory.personal import PersonalMemory
from server.memory.store import ConversationStore
from server.tests.fakes import FakeChat
from server.tests.test_ws import SETTINGS, TOKEN, _probe, connect
from tools import vega_mcp


def test_se_presenta_y_ensena_sus_herramientas() -> None:
    init = vega_mcp.handle({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
    assert init and init["result"]["serverInfo"]["name"] == "vega"
    assert vega_mcp.handle({"jsonrpc": "2.0", "method": "notifications/initialized"}) is None
    tools = vega_mcp.handle({"jsonrpc": "2.0", "id": 2, "method": "tools/list"})
    assert tools and [t["name"] for t in tools["result"]["tools"]] == ["preguntar_a_vega", "vega_dice"]
    unknown = vega_mcp.handle({"jsonrpc": "2.0", "id": 3, "method": "resources/list"})
    assert unknown and unknown["error"]["code"] == -32601


def test_las_herramientas_llaman_a_vega(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(vega_mcp, "ask", lambda text: f"respuesta a {text}")
    monkeypatch.setattr(vega_mcp, "say", lambda text: "Vega lo ha dicho en el teléfono.")
    reply = vega_mcp.handle({
        "jsonrpc": "2.0", "id": 4, "method": "tools/call",
        "params": {"name": "preguntar_a_vega", "arguments": {"texto": "¿cómo está el PC?"}},
    })  # fmt: skip
    assert reply and reply["result"] == {
        "content": [{"type": "text", "text": "respuesta a ¿cómo está el PC?"}],
        "isError": False,
    }
    empty = vega_mcp.handle({
        "jsonrpc": "2.0", "id": 5, "method": "tools/call", "params": {"name": "vega_dice", "arguments": {}},
    })  # fmt: skip
    assert empty and empty["result"]["isError"]


def test_sin_servidor_lo_dice(monkeypatch: pytest.MonkeyPatch) -> None:
    def down() -> Any:
        raise vega_mcp.VegaError("El servidor de Vega no está en marcha en este PC.")

    monkeypatch.setattr(vega_mcp, "_open", down)
    text, error = vega_mcp.call("vega_dice", {"texto": "hola"})
    assert error and "no está en marcha" in text


class Phone:
    def __init__(self) -> None:
        self.said: list[str] = []

    async def greet(self, text: str) -> None:
        self.said.append(text)


def test_announce_solo_habla_en_el_telefono() -> None:
    hub = Hub(PersonalMemory(ConversationStore(":memory:")))
    phone, desktop = Phone(), Phone()
    assert not asyncio.run(hub.announce("hola"))  # sin teléfono
    hub.add(phone, "phone")  # type: ignore[arg-type]
    hub.add(desktop, "desktop")  # type: ignore[arg-type]
    assert asyncio.run(hub.announce("La cena está lista."))
    assert phone.said == ["La cena está lista."] and desktop.said == []


def test_solo_el_escritorio_puede_pedir_un_aviso() -> None:
    app = create_app(
        SETTINGS, token=TOKEN, llm_probe=_probe, chat_model=FakeChat(), store=ConversationStore(":memory:")
    )
    with connect(TestClient(app, base_url="http://127.0.0.1:8000")) as ws:
        ws.send_json({"type": "hello", "token": TOKEN, "role": "desktop"})
        ws.send_json({"type": "announce", "text": "hola"})
        while (event := ws.receive_json())["type"] != "action_result":
            pass
    assert event == {
        "type": "action_result",
        "id": "announce",
        "ok": False,
        "message": "El teléfono no está conectado.",
    }
