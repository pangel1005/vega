"""Tus jugadas: los últimos clips de NVIDIA (Vídeos\\NVIDIA\\<juego>\\*.mp4), para verlos desde el teléfono.

Al teléfono solo viaja la lista (juego, cuándo, cuánto ocupa) y una miniatura pequeña de cada clip; el vídeo
se reproduce en el PC al tocarlo. Las miniaturas las saca ffmpeg con la CPU y prioridad baja (nunca la GPU:
puede estar jugándose), una vez por clip, y se guardan en data/clips.
"""

from __future__ import annotations

import hashlib
import logging
import os
import re
import shutil
import subprocess
import time
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path

log = logging.getLogger(__name__)

DEFAULT_ROOT = Path.home() / "Videos" / "NVIDIA"
MAX_CLIPS = 12
SCAN_SECONDS = 30.0  # mirar la carpeta más a menudo no sirve de nada (los clips no salen cada segundo)
_BELOW_NORMAL = 0x00004000  # BELOW_NORMAL_PRIORITY_CLASS: no le quita CPU al juego
_NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)
# «Rainbow Six 2026.12.12 - 00.54.37.04.DVR.mp4»: la fecha y la hora en que se guardó.
_STAMP = re.compile(r"(\d{4})\.(\d{2})\.(\d{2}) - (\d{2})\.(\d{2})\.(\d{2})")
_NAMES = {"desktop": "Escritorio"}


@dataclass(frozen=True)
class Clip:
    id: str
    game: str
    at: datetime
    size: int
    path: Path


def clip_id(path: Path) -> str:
    return hashlib.sha1(str(path).lower().encode("utf-8")).hexdigest()[:16]


def when(path: Path) -> datetime:
    """Cuándo se grabó: del nombre del archivo, o de su fecha si el nombre no la trae."""
    if m := _STAMP.search(path.name):
        try:
            y, mo, d, h, mi, s = (int(g) for g in m.groups())
            return datetime(y, mo, d, h, mi, s)
        except ValueError:
            pass
    return datetime.fromtimestamp(path.stat().st_mtime)


def game_name(folder: str) -> str:
    return _NAMES.get(folder.lower(), " ".join(folder.split()))


def scan(root: Path, limit: int = MAX_CLIPS) -> list[Clip]:
    """Los últimos clips (el más nuevo primero), uno por archivo .mp4 de cada carpeta de juego."""
    found: list[tuple[float, Path]] = []
    try:
        folders = [f for f in root.iterdir() if f.is_dir()]
    except OSError:
        return []
    for folder in folders:
        try:
            for item in folder.iterdir():
                if item.suffix.lower() == ".mp4" and item.is_file():
                    found.append((item.stat().st_mtime, item))
        except OSError:
            continue
    found.sort(key=lambda f: f[0], reverse=True)
    clips = []
    for _, path in found[:limit]:
        try:
            clips.append(
                Clip(clip_id(path), game_name(path.parent.name), when(path), path.stat().st_size, path)
            )
        except OSError:
            continue
    return clips


class ClipShelf:
    def __init__(
        self, root: Path = DEFAULT_ROOT, cache: Path | None = None, ffmpeg: str | None = None
    ) -> None:
        self._root = root
        self._cache = cache
        self._ffmpeg = ffmpeg if ffmpeg is not None else shutil.which("ffmpeg")
        self._clips: list[Clip] = []
        self._scanned = -SCAN_SECONDS

    def clips(self, now: float | None = None) -> list[Clip]:
        """La lista, leída de la carpeta como mucho cada 30 s (bloquea un poco: llamar en un hilo)."""
        t = time.monotonic() if now is None else now
        if t - self._scanned >= SCAN_SECONDS:
            self._clips = scan(self._root)
            self._scanned = t
        return self._clips

    def _find(self, clip: str) -> Clip | None:
        return next((c for c in self._clips if c.id == clip), None)

    def thumb(self, clip: str) -> bytes | None:
        """Miniatura JPEG (320 px de ancho) de un clip de la lista; se hace una vez y se guarda."""
        found = self._find(clip)
        if found is None or self._cache is None or self._ffmpeg is None:
            return None
        out = self._cache / f"{found.id}.jpg"
        if not out.is_file():
            self._cache.mkdir(parents=True, exist_ok=True)
            try:
                subprocess.run(
                    [self._ffmpeg, "-v", "error", "-y", "-ss", "2", "-i", str(found.path), "-frames:v", "1",
                     "-vf", "scale=320:-2", "-q:v", "5", str(out)],
                    capture_output=True,
                    timeout=20,
                    creationflags=_NO_WINDOW | _BELOW_NORMAL,
                )  # fmt: skip
            except (OSError, subprocess.SubprocessError):
                log.debug("ffmpeg no pudo sacar la miniatura de un clip", exc_info=True)
                return None
        try:
            return out.read_bytes()
        except OSError:
            return None

    def play(self, clip: str) -> bool:
        """Reproduce el clip en el PC con el reproductor de siempre. False si ya no existe."""
        found = self._find(clip)
        if found is None or not found.path.is_file():
            return False
        try:
            os.startfile(found.path)  # type: ignore[attr-defined,unused-ignore]
        except OSError:
            return False
        return True
