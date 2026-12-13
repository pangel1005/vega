"""Encender el PC desde Vega: qué tarjeta de red usar y que el teléfono lo sepa al conectarse."""

import json

from server.device.wake import broadcast_of, parse_adapters


def adapters(*items: dict[str, object]) -> str:
    return json.dumps(list(items) if len(items) != 1 else items[0])


def test_la_difusion_de_la_red_de_casa() -> None:
    assert broadcast_of("10.0.0.5", 24) == "10.0.0.255"
    assert broadcast_of("192.168.1.40", 16) == "192.168.255.255"


def test_una_sola_tarjeta_viene_como_objeto_y_no_como_lista() -> None:
    one = adapters({"mac": "D8-BB-C1-09-DC-B4", "ip": "10.0.0.5", "prefix": 24, "wired": True})
    assert parse_adapters(one) == ("D8:BB:C1:09:DC:B4", "10.0.0.255")


def test_con_cable_antes_que_wifi() -> None:
    text = adapters(
        {"mac": "AA-AA-AA-AA-AA-AA", "ip": "192.168.1.20", "prefix": 24, "wired": False},
        {"mac": "D8-BB-C1-09-DC-B4", "ip": "10.0.0.5", "prefix": 24, "wired": True},
    )
    assert parse_adapters(text) == ("D8:BB:C1:09:DC:B4", "10.0.0.255")


def test_sin_red_util_no_hay_nada() -> None:
    assert parse_adapters("") is None
    assert parse_adapters("no es json") is None
    # Sin IPv4, con una IP pública o de enlace local (sin router), o con una MAC rara: no sirve.
    assert (
        parse_adapters(adapters({"mac": "D8-BB-C1-09-DC-B4", "ip": None, "prefix": None, "wired": True}))
        is None
    )
    assert (
        parse_adapters(adapters({"mac": "D8-BB-C1-09-DC-B4", "ip": "8.8.8.8", "prefix": 24, "wired": True}))
        is None
    )
    assert (
        parse_adapters(
            adapters({"mac": "D8-BB-C1-09-DC-B4", "ip": "169.254.3.4", "prefix": 16, "wired": True})
        )
        is None
    )
    assert parse_adapters(adapters({"mac": "xx", "ip": "10.0.0.5", "prefix": 24, "wired": True})) is None


def test_el_telefono_lo_sabe_al_conectarse() -> None:
    from fastapi.testclient import TestClient

    from server.app import create_app
    from server.memory.store import ConversationStore
    from server.tests.fakes import FakeChat
    from server.tests.test_ws import SETTINGS, TOKEN, _probe, connect

    app = create_app(
        SETTINGS, token=TOKEN, llm_probe=_probe, chat_model=FakeChat(), store=ConversationStore(":memory:"),
        wake=lambda: ("D8:BB:C1:09:DC:B4", "10.0.0.255"),
    )  # fmt: skip
    with connect(TestClient(app, base_url="http://127.0.0.1:8000")) as ws:
        ws.send_json({"type": "hello", "token": TOKEN})
        events = [ws.receive_json() for _ in range(3)]
    assert {"type": "wake", "mac": "D8:BB:C1:09:DC:B4", "broadcast": "10.0.0.255"} in events
