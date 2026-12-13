"""La imagen del teléfono para la cámara propia «Vega (teléfono)» (camera/vegacam), sin OBS ni ventanas.

El servidor de scrcpy (el de scrcpy, sin su ventana) corre en el teléfono y manda la cámara en H.264 por
el cable; ffmpeg la descodifica con la CPU y con prioridad baja a NV12 de 1280×720; y aquí se copia cada
imagen en C:\\ProgramData\\Vega\\camara.nv12, de donde la lee la cámara. Si las imágenes dejan de llegar, la
cámara enseña «sin señal» sola a los 2 segundos.

El archivo tiene una cabecera y dos huecos: se escribe en el que no se está leyendo y luego se cambia `slot`
(ver camera/vegacam/common.h, que manda).
"""

from __future__ import annotations

import contextlib
import logging
import mmap
import os
import shutil
import struct
import subprocess
import sys
import threading
import time
from collections.abc import Callable
from pathlib import Path
from typing import IO, Any, Literal

log = logging.getLogger(__name__)

Facing = Literal["front", "back"]

FRAMES_DIR = Path(r"C:\ProgramData\Vega")
FRAMES_FILE = FRAMES_DIR / "camara.nv12"
DLL = Path(os.environ.get("PROGRAMFILES", r"C:\Program Files")) / "Vega" / "VegaCam.dll"
CAMERA_NAME = "Vega (teléfono)"

MAGIC = 0x4D434756  # «VGCM»
WIDTH, HEIGHT = 1280, 720
FRAME_BYTES = WIDTH * HEIGHT * 3 // 2
HEADER = struct.Struct("<IIIIQQ")  # magic, width, height, slot, frame, reserved
FILE_BYTES = HEADER.size + 2 * FRAME_BYTES

PORT = 27199
SCID = "7e9a0001"  # en hexadecimal: el teléfono escucha en «scrcpy_7e9a0001»
REMOTE_JAR = "/data/local/tmp/vega-cam.jar"

_NO_WINDOW = 0x08000000 if sys.platform == "win32" else 0
_BELOW_NORMAL = 0x00004000 if sys.platform == "win32" else 0


def installed(dll: Path = DLL, frames_dir: Path = FRAMES_DIR) -> bool:
    """¿Está instalada la cámara propia (camera/vegacam/install.ps1)?"""
    return dll.is_file() and frames_dir.is_dir()


def server_jar(scrcpy: Path | None) -> Path | None:
    """El servidor de scrcpy que va junto a scrcpy.exe (es el que se manda al teléfono)."""
    if scrcpy is None:
        return None
    jar = scrcpy.parent / "scrcpy-server"
    return jar if jar.is_file() else None


def scrcpy_version(scrcpy: Path, run: Callable[..., Any] = subprocess.run) -> str | None:
    """El servidor solo arranca si se le dice su versión exacta («scrcpy 5.0.1 <…>» → 5.0.1)."""
    try:
        out = run(
            [str(scrcpy), "--version"], capture_output=True, text=True, timeout=15, check=False,
            creationflags=_NO_WINDOW,
        ).stdout  # fmt: skip
    except (OSError, subprocess.SubprocessError):
        return None
    first = str(out).split()
    return first[1] if len(first) > 1 and first[0] == "scrcpy" else None


def server_args(version: str, facing: Facing, size: str, zoom: float = 1.0, torch: bool = False) -> list[str]:
    """La orden para el teléfono: solo la cámara, sin sonido ni control, en H.264 sin cabeceras de scrcpy."""
    args = [
        f"CLASSPATH={REMOTE_JAR}", "app_process", "/", "com.genymobile.scrcpy.Server", version,
        f"scid={SCID}", "tunnel_forward=true", "audio=false", "control=false", "cleanup=false",
        "raw_stream=true", "video_source=camera", f"camera_facing={facing}", f"camera_size={size}",
        "camera_fps=30",
    ]  # fmt: skip
    if zoom > 1.0:
        args.append(f"camera_zoom={zoom:g}")
    if torch and facing == "back":  # la frontal no tiene linterna
        args.append("camera_torch=true")
    return args


def ffmpeg_args(ffmpeg: str, rotate: int) -> list[str]:
    """H.264 del teléfono → NV12 1280×720 por la salida estándar (girada y encajada, sin deformar)."""
    turn = {90: "transpose=1,", 180: "hflip,vflip,", 270: "transpose=2,"}.get(rotate, "")
    fit = (
        f"{turn}scale={WIDTH}:{HEIGHT}:force_original_aspect_ratio=decrease,"
        f"pad={WIDTH}:{HEIGHT}:(ow-iw)/2:(oh-ih)/2,format=nv12"
    )
    return [
        ffmpeg, "-v", "error", "-flags", "low_delay", "-threads", "2",
        "-f", "h264", "-i", f"tcp://127.0.0.1:{PORT}", "-vf", fit, "-f", "rawvideo", "-pix_fmt", "nv12", "-",
    ]  # fmt: skip


class FrameWriter:
    """Escribe imágenes en el archivo que lee la cámara."""

    def __init__(self, path: Path = FRAMES_FILE) -> None:
        self._file = open(path, "a+b")  # noqa: SIM115 — vive tanto como el escritor
        self._file.truncate(FILE_BYTES)
        self._map = mmap.mmap(self._file.fileno(), FILE_BYTES)
        _, _, _, slot, frame, _ = HEADER.unpack_from(self._map, 0)
        self._slot, self._frame = slot & 1, frame
        HEADER.pack_into(self._map, 0, MAGIC, WIDTH, HEIGHT, self._slot, self._frame, 0)

    def buffer(self) -> memoryview:
        """El hueco libre: se llena y luego se llama a `publish`."""
        start = HEADER.size + (1 - self._slot) * FRAME_BYTES
        return memoryview(self._map)[start : start + FRAME_BYTES]

    def publish(self) -> None:
        self._slot = 1 - self._slot
        self._frame += 1
        HEADER.pack_into(self._map, 0, MAGIC, WIDTH, HEIGHT, self._slot, self._frame, 0)

    def close(self) -> None:
        self._map.close()
        self._file.close()


def _read_exact(stream: IO[bytes], into: memoryview) -> bool:
    got = 0
    while got < len(into):
        n = stream.readinto(into[got:])  # type: ignore[attr-defined]
        if not n:
            return False
        got += n
    return True


class PhoneFeed:
    """Enciende y apaga la imagen del teléfono para la cámara propia."""

    def __init__(
        self,
        adb: str,
        jar: Path,
        version: str,
        ffmpeg: str,
        *,
        frames: Path = FRAMES_FILE,
        popen: Callable[..., Any] = subprocess.Popen,
        run: Callable[..., Any] = subprocess.run,
        sleep: Callable[[float], None] = time.sleep,
    ) -> None:
        self._adb, self._jar, self._version, self._ffmpeg = adb, jar, version, ffmpeg
        self._frames = frames
        self._popen, self._run, self._sleep = popen, run, sleep
        self._lock = threading.Lock()
        self._phone: Any = None
        self._decoder: Any = None
        self._thread: threading.Thread | None = None
        self._stop = threading.Event()
        self.frames = 0  # imágenes pasadas a la cámara desde el último encendido

    def is_on(self) -> bool:
        return self._thread is not None and self._thread.is_alive()

    def _adb_run(self, *args: str) -> None:
        self._run([self._adb, *args], capture_output=True, timeout=30, check=False, creationflags=_NO_WINDOW)

    def start(self, facing: Facing, size: str, rotate: int, zoom: float = 1.0, torch: bool = False) -> None:
        """Arranca (o rearranca con otros ajustes). Bloquea un par de segundos: llamar en un hilo."""
        self.stop()
        with self._lock:
            self._adb_run("push", str(self._jar), REMOTE_JAR)
            self._adb_run("forward", f"tcp:{PORT}", f"localabstract:scrcpy_{SCID}")
            self._phone = self._popen(
                [self._adb, "shell", *server_args(self._version, facing, size, zoom, torch)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                creationflags=_NO_WINDOW,
            )
            self._stop.clear()
            self.frames = 0
            self._thread = threading.Thread(
                target=self._pump, args=(rotate,), name="camara-propia", daemon=True
            )
            self._thread.start()
        log.info(
            "Cámara propia: imagen del teléfono (%s) encendida", "frontal" if facing == "front" else "trasera"
        )

    def _pump(self, rotate: int) -> None:
        """Lanza ffmpeg (reintenta mientras el teléfono abre la cámara) y copia cada imagen al archivo."""
        try:
            writer = FrameWriter(self._frames)
        except OSError:
            log.warning("No puedo escribir en %s: ¿está instalada la cámara?", self._frames, exc_info=True)
            return
        try:
            for _ in range(10):
                if self._stop.is_set():
                    return
                decoder = self._popen(
                    ffmpeg_args(self._ffmpeg, rotate),
                    stdout=subprocess.PIPE,
                    stderr=subprocess.DEVNULL,
                    creationflags=_NO_WINDOW | _BELOW_NORMAL,
                )
                self._decoder = decoder
                while not self._stop.is_set() and _read_exact(decoder.stdout, writer.buffer()):
                    writer.publish()
                    self.frames += 1
                decoder.kill()
                if self.frames or self._stop.is_set():
                    break  # se cortó después de funcionar (cable, teléfono): no se insiste
                self._sleep(0.5)  # el teléfono aún no escuchaba
            if not self._stop.is_set():
                log.warning("Cámara propia: el teléfono dejó de mandar imagen (%d imágenes)", self.frames)
        finally:
            writer.close()

    def stop(self) -> None:
        with self._lock:
            self._stop.set()
            for proc in (self._decoder, self._phone):
                if proc is not None:
                    with contextlib.suppress(OSError):
                        proc.kill()
            thread, self._thread = self._thread, None
            self._decoder = self._phone = None
        if thread is not None:
            thread.join(timeout=5)
            self._adb_run("forward", "--remove", f"tcp:{PORT}")
            # El servidor del teléfono se cierra solo al perder la conexión.


def make_feed(adb: str, scrcpy: Path | None, ffmpeg: str | None = None) -> PhoneFeed | None:
    """La imagen del teléfono para la cámara propia, si está instalada y hay con qué hacerla."""
    jar = server_jar(scrcpy)
    ffmpeg = ffmpeg if ffmpeg is not None else shutil.which("ffmpeg")
    if not installed() or jar is None or ffmpeg is None or scrcpy is None:
        return None
    version = scrcpy_version(scrcpy)
    return PhoneFeed(adb, jar, version, ffmpeg) if version else None
