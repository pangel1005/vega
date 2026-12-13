"""Vega como servidor MCP: para que Claude (la app de escritorio o Claude Code) hable con Vega.

    uv run --directory <carpeta de Vega> python -m tools.vega_mcp

Habla MCP por la entrada y salida estándar (JSON-RPC, un mensaje por línea), sin dependencias nuevas, y
se conecta al servidor de Vega en este PC como la app de escritorio (con el token de config/token.txt, que
nunca se enseña).

Herramientas:
- preguntar_a_vega: le escribe a Vega y devuelve su respuesta (cómo está el PC, qué tienes hoy, recordatorios,
  entregas de Moodle, notas…). Ojo: igual que si le escribieras, puede pulsar botones del panel que no piden
  confirmación (los que la piden, como apagar el PC, no se confirman nunca desde aquí).
- vega_dice: Vega dice un texto en voz alta en el teléfono (y sale como aviso).
"""

from __future__ import annotations

import contextlib
import json
import sys
from collections.abc import Iterator
from typing import Any

from websockets.sync.client import ClientConnection, connect

from server.core.config import load_settings
from server.core.token import TOKEN_FILE

PROTOCOL = "2025-06-18"
TIMEOUT_S = 90.0

TOOLS: list[dict[str, Any]] = [
    {
        "name": "preguntar_a_vega",
        "description": (
            "Le escribe a Vega, el asistente personal de este PC, y devuelve lo que contesta. Sirve para "
            "saber cómo está el PC, qué hay hoy (recordatorios, entregas de Moodle, el tiempo), apuntar un "
            "recordatorio («recuérdame llamar a Ana a las 6») o una nota. Puede pulsar botones del panel que "
            "no piden confirmación."
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "texto": {"type": "string", "description": "Lo que le dirías a Vega, en español."}
            },
            "required": ["texto"],
        },
    },
    {
        "name": "vega_dice",
        "description": "Vega dice este texto en voz alta en el teléfono (sale como aviso). Hasta 500 letras.",
        "inputSchema": {
            "type": "object",
            "properties": {"texto": {"type": "string", "description": "Lo que Vega debe decir."}},
            "required": ["texto"],
        },
    },
]


class VegaError(Exception):
    """No se pudo hablar con Vega: el mensaje es para quien la usa."""


@contextlib.contextmanager
def _open() -> Iterator[ClientConnection]:
    settings = load_settings()
    try:
        token = TOKEN_FILE.read_text(encoding="utf-8").strip()
    except OSError as exc:
        raise VegaError("No encuentro el token de Vega (config/token.txt): ¿está instalada?") from exc
    try:
        ws = connect(f"ws://127.0.0.1:{settings.server.port}/ws", open_timeout=5, max_size=None)
    except OSError as exc:
        raise VegaError("El servidor de Vega no está en marcha en este PC.") from exc
    with ws:
        ws.send(json.dumps({"type": "hello", "token": token, "role": "desktop"}))
        yield ws


def _until(ws: ClientConnection, done: Any) -> dict[str, Any]:
    """Lee eventos (saltando el audio y lo demás) hasta el que buscamos."""
    while True:
        try:
            raw = ws.recv(timeout=TIMEOUT_S)
        except TimeoutError as exc:
            raise VegaError("Vega tarda demasiado en contestar.") from exc
        if isinstance(raw, bytes):
            continue
        event = json.loads(raw)
        if event.get("type") == "error":
            raise VegaError(str(event.get("message", "Vega dio un error.")))
        if done(event):
            return dict(event)


def ask(text: str) -> str:
    with _open() as ws:
        ws.send(json.dumps({"type": "chat", "text": text[:4000]}))
        event = _until(ws, lambda e: e.get("type") in ("done", "confirm"))
    if event["type"] == "confirm":
        return f"Vega pide confirmación para eso («{event.get('message', '')}»); desde aquí no se confirma."
    return str(event.get("text", ""))


def say(text: str) -> str:
    with _open() as ws:
        ws.send(json.dumps({"type": "announce", "text": text[:500]}))
        event = _until(ws, lambda e: e.get("type") == "action_result" and e.get("id") == "announce")
    return str(event.get("message", ""))


def call(name: str, args: dict[str, Any]) -> tuple[str, bool]:
    """(texto, ¿error?) de una herramienta."""
    text = str(args.get("texto", "")).strip()
    if not text:
        return "Falta el texto.", True
    try:
        if name == "preguntar_a_vega":
            return ask(text), False
        if name == "vega_dice":
            return say(text), False
    except VegaError as exc:
        return str(exc), True
    return f"No conozco la herramienta {name!r}.", True


def handle(msg: dict[str, Any]) -> dict[str, Any] | None:
    """La respuesta JSON-RPC a un mensaje (None para las notificaciones, que no se contestan)."""
    method, mid = msg.get("method"), msg.get("id")
    if mid is None:
        return None
    if method == "initialize":
        result: dict[str, Any] = {
            "protocolVersion": PROTOCOL,
            "capabilities": {"tools": {}},
            "serverInfo": {"name": "vega", "version": "1.0"},
        }
    elif method == "ping":
        result = {}
    elif method == "tools/list":
        result = {"tools": TOOLS}
    elif method == "tools/call":
        params = msg.get("params") or {}
        text, error = call(str(params.get("name", "")), params.get("arguments") or {})
        result = {"content": [{"type": "text", "text": text}], "isError": error}
    else:
        return {
            "jsonrpc": "2.0",
            "id": mid,
            "error": {"code": -32601, "message": f"Método desconocido: {method}"},
        }
    return {"jsonrpc": "2.0", "id": mid, "result": result}


def main() -> int:
    # MCP va siempre en UTF-8 (la consola de Windows usaría otra codificación y rompería las tildes).
    sys.stdin.reconfigure(encoding="utf-8")  # type: ignore[union-attr]
    sys.stdout.reconfigure(encoding="utf-8")  # type: ignore[union-attr]
    for line in sys.stdin:
        if not line.strip():
            continue
        try:
            msg = json.loads(line)
        except ValueError:
            reply: dict[str, Any] | None = {
                "jsonrpc": "2.0",
                "id": None,
                "error": {"code": -32700, "message": "JSON no válido"},
            }
        else:
            reply = handle(msg) if isinstance(msg, dict) else None
        if reply is not None:
            sys.stdout.write(json.dumps(reply, ensure_ascii=False) + "\n")
            sys.stdout.flush()
    return 0


if __name__ == "__main__":
    sys.exit(main())
