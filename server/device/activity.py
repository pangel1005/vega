"""Qué haces en el PC, para que la cara de Vega reaccione.

Gafas si programas, curiosa en el navegador, se aburre si te vas…

Solo se mira el tipo de programa que tienes delante y cuánto hace que tocaste el teclado o el ratón:
- El tipo sale del nombre del ejecutable de la ventana en primer plano («code.exe» → «code»). Nunca se lee el
  título de la ventana ni lo que escribes, y al teléfono solo va la categoría (no el nombre del programa).
- El tiempo sin tocar nada es el de Windows (`GetLastInputInfo`), en segundos.
Todo se queda entre el PC y el teléfono. Cuesta casi nada: dos llamadas a Windows cada pocos segundos.
"""

from __future__ import annotations

import ctypes
import logging
import sys
import time
from collections.abc import Callable
from dataclasses import dataclass

import psutil

log = logging.getLogger(__name__)

# Categorías: el nombre del ejecutable (en minúsculas, sin «.exe») → qué tipo de cosa es.
_KINDS: dict[str, tuple[str, ...]] = {
    "code": (
        "code",
        "code - insiders",
        "cursor",
        "devenv",
        "idea64",
        "pycharm64",
        "studio64",
        "rider64",
        "webstorm64",
        "sublime_text",
        "notepad++",
        "windowsterminal",
        "wt",
        "cmd",
        "powershell",
        "pwsh",
        "wezterm-gui",
        "alacritty",
        "mintty",
        "claude",
        "zed",
    ),
    "browser": ("chrome", "msedge", "firefox", "brave", "opera", "opera_gx", "vivaldi", "arc", "zen"),
    "chat": ("discord", "whatsapp", "telegram", "slack", "teams", "ms-teams", "signal", "element"),
    "video": ("vlc", "mpc-hc64", "mpc-hc", "mpc-be64", "potplayer64", "potplayermini64", "netflix", "obs64"),
    "work": ("winword", "excel", "powerpnt", "onenote", "notion", "obsidian", "acrobat", "acrord32", "figma"),
    "files": ("explorer",),
    "locked": ("lockapp", "logonui"),
}
_BY_EXE = {exe: kind for kind, names in _KINDS.items() for exe in names}


@dataclass(frozen=True)
class Activity:
    kind: str  # code, browser, chat, video, work, files, locked u «other»
    idle: int  # segundos sin tocar el teclado ni el ratón


def kind_of(exe: str) -> str:
    """La categoría de un ejecutable («Code.exe» → «code»); «other» si no se conoce."""
    name = exe.lower().removesuffix(".exe").strip()
    return _BY_EXE.get(name, "other")


class _LastInput(ctypes.Structure):
    _fields_ = [("cbSize", ctypes.c_uint), ("dwTime", ctypes.c_uint)]


def _idle_seconds() -> int:
    info = _LastInput()
    info.cbSize = ctypes.sizeof(_LastInput)
    if not ctypes.windll.user32.GetLastInputInfo(ctypes.byref(info)):
        return 0
    # Los dos relojes son de 32 bits en milisegundos y dan la vuelta a los 49 días:
    # la resta, también de 32 bits.
    ms = (ctypes.windll.kernel32.GetTickCount() - info.dwTime) & 0xFFFFFFFF
    return ms // 1000


def _foreground_exe() -> str | None:
    user32 = ctypes.windll.user32
    hwnd = user32.GetForegroundWindow()
    if not hwnd:
        return None
    pid = ctypes.c_ulong()
    user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
    if not pid.value:
        return None
    try:
        return psutil.Process(int(pid.value)).name()
    except (psutil.Error, OSError):
        return None


def read_activity() -> Activity | None:
    """Qué programa tienes delante y cuánto llevas sin tocar nada (None fuera de Windows o si falla)."""
    if sys.platform != "win32":
        return None
    try:
        exe = _foreground_exe()
        # Sin ventana delante (un instante al cambiar de ventana): «other». El bloqueo se nota
        # por LockApp o porque el tiempo sin tocar nada crece.
        return Activity(kind_of(exe) if exe else "other", _idle_seconds())
    except Exception as exc:  # nunca debe tumbar la telemetría
        log.debug("No pude leer la actividad: %s", type(exc).__name__)
        return None


def _fullscreen_pid() -> tuple[int, str] | None:
    """(pid, ejecutable) del programa a pantalla completa que tienes delante, o None."""
    if sys.platform != "win32":
        return None
    state = ctypes.c_int()
    ctypes.windll.shell32.SHQueryUserNotificationState(ctypes.byref(state))
    if state.value not in (2, 3):  # ocupado (pantalla completa sin bordes) o Direct3D en exclusiva
        return None
    user32 = ctypes.windll.user32
    pid = ctypes.c_ulong()
    user32.GetWindowThreadProcessId(user32.GetForegroundWindow(), ctypes.byref(pid))
    if not pid.value:
        return None
    try:
        return int(pid.value), psutil.Process(int(pid.value)).name()
    except (psutil.Error, OSError):
        return None


class FullscreenWatch:
    """Reconoce un juego que no viene de Steam, Epic ni otra tienda conocida, para dejarle la gráfica.

    Cuenta como juego un programa sin categoría (ni navegador, ni vídeo, ni chat…) que lleve unos segundos a
    pantalla completa. Desde ahí cuenta hasta que se cierra, aunque cambies de ventana un momento."""

    def __init__(
        self,
        probe: Callable[[], tuple[int, str] | None] = _fullscreen_pid,
        alive: Callable[[int], bool] = psutil.pid_exists,
        clock: Callable[[], float] = time.monotonic,
        after: float = 8.0,
    ) -> None:
        self._probe = probe
        self._alive = alive
        self._clock = clock
        self._after = after
        self._candidate: tuple[int, float] | None = None
        self._game: int | None = None

    def active(self) -> bool:
        if self._game is not None:
            if self._alive(self._game):
                return True
            self._game = None
        found = self._probe()
        if found is None or kind_of(found[1]) != "other":
            self._candidate = None
            return False
        now = self._clock()
        if self._candidate is None or self._candidate[0] != found[0]:
            self._candidate = (found[0], now)
        if now - self._candidate[1] < self._after:
            return False
        self._game = found[0]
        log.info("Pantalla completa: %s cuenta como juego", found[1])
        return True
