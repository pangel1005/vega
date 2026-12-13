"""Tus jugadas: los últimos clips de NVIDIA, su miniatura y reproducirlos en el PC."""

import asyncio
import os
from datetime import datetime
from pathlib import Path

from server.core.hub import Hub
from server.device.clips import ClipShelf, clip_id, game_name, scan, when
from server.memory.personal import PersonalMemory
from server.memory.store import ConversationStore


def clip(root: Path, game: str, name: str, mtime: float, size: int = 3_000_000) -> Path:
    path = root / game / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"\0" * size)
    os.utime(path, (mtime, mtime))
    return path


def test_la_fecha_sale_del_nombre() -> None:
    path = Path("R6 2026.12.12 - 00.54.37.04.DVR.mp4")
    assert when(path) == datetime(2026, 12, 12, 0, 54, 37)
    assert game_name("Desktop") == "Escritorio"
    assert game_name("Tom Clancy's Rainbow Six  Siege") == "Tom Clancy's Rainbow Six Siege"


def test_los_mas_nuevos_primero_y_solo_mp4(tmp_path: Path) -> None:
    clip(tmp_path, "Rocket League", "Rocket League 2026.12.01 - 10.00.00.01.mp4", 1_000)
    clip(tmp_path, "Desktop", "Desktop 2026.12.11 - 00.03.39.03.DVR.mp4", 3_000)
    clip(tmp_path, "Desktop", "nota.txt", 4_000)
    clips = scan(tmp_path)
    assert [c.game for c in clips] == ["Escritorio", "Rocket League"]
    assert clips[0].at == datetime(2026, 12, 11, 0, 3, 39)
    assert scan(tmp_path, limit=1)[0].game == "Escritorio"
    assert scan(tmp_path / "no-existe") == []


def test_reproducir_solo_lo_que_esta_en_la_lista(tmp_path: Path) -> None:
    shelf = ClipShelf(tmp_path, ffmpeg="")
    shelf.clips(now=0)
    assert not shelf.play("0123456789abcdef")  # un id que no es de la lista no abre nada
    assert shelf.thumb("0123456789abcdef") is None


def test_la_miniatura_se_hace_una_vez(tmp_path: Path) -> None:
    path = clip(tmp_path / "v", "R6", "R6 2026.12.12 - 00.54.37.04.DVR.mp4", 1_000)
    cache = tmp_path / "cache"
    cache.mkdir()
    (cache / f"{clip_id(path)}.jpg").write_bytes(b"jpeg")  # ya hecha: no se llama a ffmpeg
    shelf = ClipShelf(tmp_path / "v", cache=cache, ffmpeg="no-existe.exe")
    shelf.clips(now=0)
    assert shelf.thumb(clip_id(path)) == b"jpeg"


class Phone:
    def __init__(self) -> None:
        self.events: list[object] = []

    async def send_event(self, event: object) -> None:
        self.events.append(event)


def test_el_telefono_recibe_la_lista_solo_si_cambia(tmp_path: Path) -> None:
    clip(tmp_path, "R6", "R6 2026.12.12 - 00.54.37.04.DVR.mp4", 1_000)
    hub = Hub(PersonalMemory(ConversationStore(":memory:")), clips=ClipShelf(tmp_path, ffmpeg=""))
    phone = Phone()
    hub.add(phone, "phone")  # type: ignore[arg-type]
    asyncio.run(hub.send_clips())
    asyncio.run(hub.send_clips())
    sent = [e for e in phone.events if getattr(e, "type", "") == "clips"]
    assert len(sent) == 1
    item = sent[0].items[0]  # type: ignore[attr-defined]
    assert (item.game, item.mb) == ("R6", 3)
