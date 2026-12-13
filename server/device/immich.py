"""Immich (tus fotos, en Docker) no le quita procesador al juego.

Mientras hay un juego abierto se para su contenedor de aprendizaje automático (caras, búsqueda por texto),
que es el que se come el procesador y la memoria al procesar fotos; al minuto de cerrar el juego se vuelve a
arrancar y sigue con lo que tenía pendiente. Solo se arranca lo que se paró aquí: si lo paras tú a mano, se
queda parado. Las fotos se siguen viendo y subiendo mientras tanto (eso es otro contenedor).
"""

from __future__ import annotations

import asyncio
import logging
import subprocess
import sys
import time
from collections.abc import Callable
from typing import Any

log = logging.getLogger(__name__)

_NO_WINDOW = 0x08000000 if sys.platform == "win32" else 0


class Docker:
    """Lo justo de la orden `docker`: ¿está en marcha un contenedor?, pararlo y arrancarlo."""

    def __init__(self, run: Callable[..., Any] = subprocess.run) -> None:
        self._run = run

    def _docker(self, *args: str) -> str | None:
        try:
            done = self._run(
                ["docker", *args], capture_output=True, text=True, timeout=60, check=False,
                creationflags=_NO_WINDOW,
            )  # fmt: skip
        except (OSError, subprocess.SubprocessError):
            return None  # sin Docker, o Docker Desktop cerrado
        return str(done.stdout).strip() if done.returncode == 0 else None

    def running(self, name: str) -> bool | None:
        """True/False, o None si no hay Docker o no existe ese contenedor."""
        out = self._docker("inspect", "-f", "{{.State.Running}}", name)
        return None if out is None else out == "true"

    def stop(self, name: str) -> bool:
        return self._docker("stop", name) is not None

    def start(self, name: str) -> bool:
        return self._docker("start", name) is not None


class ImmichGamePause:
    def __init__(
        self,
        gaming: Callable[[], bool],
        *,
        container: str = "immich_machine_learning",
        docker: Docker | None = None,
        back_after: float = 60.0,
        poll: float = 10.0,
        clock: Callable[[], float] = time.monotonic,
    ) -> None:
        self._gaming = gaming
        self._name = container
        self._docker = docker or Docker()
        self._back_after = back_after
        self._poll = poll
        self._clock = clock
        self.stopped_by_us = False
        self._clear_since: float | None = None

    def step(self) -> None:
        """Una vuelta (bloquea: `docker` tarda; llamar en un hilo)."""
        if self._gaming():
            self._clear_since = None
            if not self.stopped_by_us and self._docker.running(self._name) and self._docker.stop(self._name):
                self.stopped_by_us = True
                log.info("Immich: reconocimiento de fotos parado mientras juegas")
            return
        if not self.stopped_by_us:
            return
        now = self._clock()
        if self._clear_since is None:
            self._clear_since = now
        if now - self._clear_since >= self._back_after and self._docker.start(self._name):
            self.stopped_by_us = False
            self._clear_since = None
            log.info("Immich: reconocimiento de fotos en marcha otra vez")

    async def run(self) -> None:
        while True:
            try:
                await asyncio.to_thread(self.step)
            except asyncio.CancelledError:
                raise
            except Exception:  # Immich nunca debe tumbar a Vega
                log.debug("No pude mirar Immich", exc_info=True)
            await asyncio.sleep(self._poll)
