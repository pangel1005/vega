"""Immich no le quita procesador al juego: su reconocimiento de fotos se para mientras juegas."""

from __future__ import annotations

import subprocess
from typing import Any

from server.device.immich import Docker, ImmichGamePause


class FakeDocker(Docker):
    def __init__(self, running: bool | None = True) -> None:
        self.state = running
        self.calls: list[str] = []

    def running(self, name: str) -> bool | None:
        return self.state

    def stop(self, name: str) -> bool:
        self.calls.append("stop")
        self.state = False
        return True

    def start(self, name: str) -> bool:
        self.calls.append("start")
        self.state = True
        return True


def test_it_stops_while_gaming_and_comes_back_a_minute_after() -> None:
    gaming, clock, docker = [True], [0.0], FakeDocker()
    pause = ImmichGamePause(lambda: gaming[0], docker=docker, clock=lambda: clock[0])
    pause.step()
    pause.step()
    assert docker.calls == ["stop"]
    gaming[0] = False
    pause.step()
    clock[0] = 30
    pause.step()
    assert docker.calls == ["stop"]  # aún no: puede que vuelvas a abrir el juego
    clock[0] = 61
    pause.step()
    assert docker.calls == ["stop", "start"] and docker.state is True


def test_what_you_stopped_yourself_stays_stopped_and_without_docker_nothing_happens() -> None:
    gaming = [True]
    off = FakeDocker(running=False)
    pause = ImmichGamePause(lambda: gaming[0], docker=off, clock=lambda: 1000.0, back_after=0)
    pause.step()
    gaming[0] = False
    pause.step()
    assert off.calls == []
    missing = FakeDocker(running=None)
    ImmichGamePause(lambda: True, docker=missing).step()
    assert missing.calls == []


def test_the_docker_command_reads_the_state() -> None:
    def run(cmd: list[str], **_: Any) -> subprocess.CompletedProcess[str]:
        if cmd[1] == "inspect":
            return subprocess.CompletedProcess(cmd, 0, "true\n", "")
        return subprocess.CompletedProcess(cmd, 1, "", "error")

    d = Docker(run)
    assert d.running("x") is True and d.stop("x") is False

    def gone(cmd: list[str], **_: Any) -> subprocess.CompletedProcess[str]:
        raise FileNotFoundError("docker")

    assert Docker(gone).running("x") is None
