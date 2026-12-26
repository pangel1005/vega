"""Lo que WinRT no da de los avisos: la foto de quien escribe y la app real de Vincular móvil.

`UserNotificationListener` solo deja leer los textos de cada aviso. Las imágenes (la foto de la
persona en WhatsApp para escritorio, el icono de la app del móvil en Vincular móvil) están en el
XML del aviso, que Windows guarda en `wpndatabase.db` (tu carpeta de usuario). Se lee una copia
de esa base solo cuando llega un aviso que aún no se ha visto.

Privacidad: como el resto de los avisos, las fotos solo viajan al teléfono por el cable y se
guardan en memoria.
"""

from __future__ import annotations

import html
import logging
import os
import re
import shutil
import sqlite3
import tempfile
import time
from dataclasses import dataclass
from pathlib import Path
from urllib.parse import unquote

log = logging.getLogger(__name__)

DB = Path(os.path.expandvars(r"%LOCALAPPDATA%\Microsoft\Windows\Notifications\wpndatabase.db"))
PACKAGES = Path(os.path.expandvars(r"%LOCALAPPDATA%\Packages"))
PHONE_LINK = "Microsoft.YourPhone"

_IMAGE = re.compile(r"<image\b([^>]*)/?>", re.S)
_TEXT = re.compile(r"<text\b[^>]*>(.*?)</text>", re.S)
_ATTR = re.compile(r'([\w-]+)="([^"]*)"')
_APP_NAME = re.compile(r"ToastNotificationAppName=([^&\"]+)")


@dataclass(frozen=True)
class ToastExtra:
    texts: list[str]  # las líneas del aviso, como en el XML
    image: Path | None  # la imagen junto al aviso (foto de la persona o icono de la app), si existe
    is_photo: bool  # la imagen es la foto de una persona (recortada en círculo), no el icono de una app
    phone_app: str  # con Vincular móvil, la app del móvil que lo manda («WhatsApp», «X»…); si no, ""


def resolve(src: str, package: str) -> Path | None:
    """La ruta en disco de la imagen de un aviso: `file:///C:\\…`, una ruta normal o `ms-appdata:///local|temp/…`."""
    src = html.unescape(src).strip()
    if src.startswith("file:///"):
        return Path(unquote(src[8:]))
    if src.startswith("ms-appdata:///"):
        where, _, rest = src[len("ms-appdata:///") :].partition("/")
        folder = {"local": "LocalState", "temp": "TempState", "roaming": "RoamingState"}.get(where.lower())
        if not folder or not package:
            return None
        return PACKAGES / package / folder / Path(unquote(rest))
    if re.match(r"^[A-Za-z]:[\\/]", src):
        return Path(src)
    return None  # ms-appx (dentro de la app instalada) o http: no son fotos de personas


def parse(payload: str, handler: str) -> ToastExtra:
    """Lee el XML de un aviso. `handler` es el id de la app en Windows (`Paquete_xxx!App` o un nombre)."""
    package = handler.split("!", 1)[0] if "_" in handler.split("!", 1)[0] else ""
    texts = [html.unescape(re.sub(r"<[^>]+>", "", t)).strip() for t in _TEXT.findall(payload)]
    image: Path | None = None
    is_photo = False
    for raw in _IMAGE.findall(payload):
        attrs = dict(_ATTR.findall(raw))
        if attrs.get("placement") != "appLogoOverride":
            continue
        path = resolve(attrs.get("src", ""), package)
        if path is None:
            continue
        image = path
        # Vincular móvil pone ahí el icono de la app del móvil (carpeta app_icons); las apps de
        # chat, la foto de la persona, recortada en círculo.
        is_photo = "app_icons" not in path.parts and attrs.get("hint-crop") == "circle"
        break
    phone_app = ""
    if handler.startswith(PHONE_LINK):
        found = _APP_NAME.search(payload)
        phone_app = html.unescape(unquote(found.group(1))).strip() if found else (texts[0] if texts else "")
    return ToastExtra(texts=texts, image=image, is_photo=is_photo, phone_app=phone_app)


class ToastExtras:
    """Copia la base de avisos de Windows cuando hace falta y guarda lo leído de cada aviso por su id."""

    def __init__(self, db: Path = DB, keep: int = 200) -> None:
        self._db = db
        self._keep = keep
        self._seen: dict[int, ToastExtra | None] = {}

    def get(self, ids: list[int]) -> dict[int, ToastExtra]:
        missing = [i for i in ids if i not in self._seen]
        if missing:
            found = self._read(missing)
            for i in missing:
                self._seen[i] = found.get(i)
            if len(self._seen) > self._keep:  # los viejos ya no están en el centro de notificaciones
                for old in sorted(self._seen)[: len(self._seen) - self._keep]:
                    del self._seen[old]
        return {i: x for i in ids if (x := self._seen.get(i)) is not None}

    def _read(self, ids: list[int]) -> dict[int, ToastExtra]:
        if not self._db.exists():
            return {}
        tmp = Path(tempfile.mkdtemp(prefix="vega-avisos-"))
        try:
            # Windows la tiene abierta: se copia (con su diario WAL) y se lee la copia, nunca la original.
            for ext in ("", "-wal"):
                src = Path(str(self._db) + ext)
                if not src.exists():
                    continue
                for _ in range(8):
                    try:
                        shutil.copyfile(src, tmp / ("w.db" + ext))
                        break
                    except PermissionError:
                        time.sleep(0.15)
            con = sqlite3.connect(tmp / "w.db")
            try:
                marks = ",".join("?" * len(ids))
                rows = con.execute(
                    "SELECT n.Id, n.Payload, h.PrimaryId FROM Notification n "
                    f"JOIN NotificationHandler h ON n.HandlerId = h.RecordId WHERE n.Id IN ({marks})",
                    ids,
                ).fetchall()
            finally:
                con.close()
            out: dict[int, ToastExtra] = {}
            for nid, payload, handler in rows:
                text = payload.decode("utf-8", "ignore") if isinstance(payload, bytes) else str(payload or "")
                out[int(nid)] = parse(text, str(handler or ""))
            return out
        except (OSError, sqlite3.Error) as exc:
            log.debug("No pude leer la base de avisos: %s", type(exc).__name__)
            return {}
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
