"""La cámara propia «Vega (teléfono)»: la orden al teléfono, ffmpeg, el archivo de imágenes y el encendido."""

from __future__ import annotations

import io
import struct
import subprocess
import threading
import time
from pathlib import Path
from typing import Any

from server.device.camera import CameraController
from server.device.vcam import (
    FILE_BYTES,
    FRAME_BYTES,
    HEADER,
    MAGIC,
    FrameWriter,
    PhoneFeed,
    ffmpeg_args,
    installed,
    scrcpy_version,
    server_args,
    server_jar,
)


def test_the_phone_gets_only_the_camera_with_zoom_and_torch_but_no_torch_on_the_front() -> None:
    args = server_args("5.0.1", "back", "1280x720", zoom=2, torch=True)
    assert args[:5] == ["CLASSPATH=/data/local/tmp/vega-cam.jar", "app_process", "/",
                        "com.genymobile.scrcpy.Server", "5.0.1"]  # fmt: skip
    assert {"raw_stream=true", "video_source=camera", "audio=false", "control=false"} <= set(args)
    assert "camera_zoom=2" in args and "camera_torch=true" in args
    front = server_args("5.0.1", "front", "1280x720", zoom=1, torch=True)
    assert "camera_torch=true" not in front and not any(a.startswith("camera_zoom") for a in front)


def test_ffmpeg_turns_and_fits_the_image_into_nv12_1280x720() -> None:
    args = ffmpeg_args("ffmpeg", 180)
    vf = args[args.index("-vf") + 1]
    assert vf.startswith("hflip,vflip,") and "pad=1280:720" in vf and vf.endswith("format=nv12")
    assert args[-5:] == ["-f", "rawvideo", "-pix_fmt", "nv12", "-"]
    assert "nobuffer" not in args  # con -fflags nobuffer ffmpeg solo da una imagen (medido)
    assert ffmpeg_args("ffmpeg", 0)[ffmpeg_args("ffmpeg", 0).index("-vf") + 1].startswith("scale=")


def test_the_scrcpy_version_and_its_server_are_found(tmp_path: Path) -> None:
    exe = tmp_path / "scrcpy.exe"
    exe.write_text("x")
    assert server_jar(exe) is None
    (tmp_path / "scrcpy-server").write_text("x")
    assert server_jar(exe) == tmp_path / "scrcpy-server"
    out = "scrcpy 5.0.1 <https://github.com/Genymobile/scrcpy>\n\nDependencies (compiled / linked):"

    def run(cmd: list[str], **_: Any) -> subprocess.CompletedProcess[str]:
        return subprocess.CompletedProcess(cmd, 0, out, "")

    assert scrcpy_version(exe, run) == "5.0.1"
    assert installed(tmp_path / "no.dll", tmp_path) is False


def test_the_writer_fills_the_free_slot_and_then_flips_it(tmp_path: Path) -> None:
    path = tmp_path / "camara.nv12"
    writer = FrameWriter(path)
    writer.buffer()[:3] = b"abc"
    writer.publish()
    writer.close()
    data = path.read_bytes()
    assert len(data) == FILE_BYTES
    magic, w, h, slot, frame, _ = HEADER.unpack_from(data, 0)
    assert (magic, w, h, slot, frame) == (MAGIC, 1280, 720, 1, 1)
    assert data[HEADER.size + FRAME_BYTES : HEADER.size + FRAME_BYTES + 3] == b"abc"
    again = FrameWriter(path)  # al volver a abrir sigue la cuenta (la cámara ve imágenes nuevas)
    again.publish()
    again.close()
    assert struct.unpack_from("<IIIIQ", path.read_bytes(), 0)[3:] == (0, 2)


class FakeProc:
    def __init__(self, stdout: Any = None) -> None:
        self.stdout = stdout
        self.killed = False

    def kill(self) -> None:
        self.killed = True


class Frames(io.RawIOBase):
    """La salida de ffmpeg: `n` imágenes y luego espera (como un vídeo en directo) hasta que la cortan."""

    def __init__(self, n: int) -> None:
        self.left = n * FRAME_BYTES
        self.cut = threading.Event()

    def readable(self) -> bool:
        return True

    def readinto(self, b: Any) -> int:
        if self.left == 0:
            self.cut.wait(5)
            return 0
        n = min(len(b), self.left, 65536)
        b[:n] = b"\x80" * n
        self.left -= n
        return n


def test_the_feed_starts_the_phone_and_ffmpeg_copies_frames_and_stops_everything(tmp_path: Path) -> None:
    calls: list[list[str]] = []
    procs: list[FakeProc] = []
    out = Frames(3)

    def popen(args: list[str], **_: Any) -> FakeProc:
        calls.append(args)
        proc = FakeProc(out if args[0] == "ffmpeg" else None)
        procs.append(proc)
        return proc

    runs: list[list[str]] = []

    def run(args: list[str], **_: Any) -> subprocess.CompletedProcess[str]:
        runs.append(args)
        return subprocess.CompletedProcess(args, 0, "", "")

    feed = PhoneFeed(
        "adb", tmp_path / "scrcpy-server", "5.0.1", "ffmpeg", frames=tmp_path / "f.nv12", popen=popen, run=run
    )
    feed.start("back", "1280x720", 180, zoom=2)
    deadline = time.time() + 5
    while feed.frames < 3 and time.time() < deadline:
        time.sleep(0.01)
    assert feed.frames == 3 and feed.is_on()
    assert runs[0][1] == "push" and runs[1][1:3] == ["forward", "tcp:27199"]
    assert calls[0][:2] == ["adb", "shell"] and "camera_zoom=2" in calls[0]
    assert calls[1][0] == "ffmpeg"
    out.cut.set()
    feed.stop()
    assert not feed.is_on() and all(p.killed for p in procs)
    assert runs[-1][1:3] == ["forward", "--remove"]


def test_with_its_own_camera_no_obs_and_no_scrcpy_window_are_opened(tmp_path: Path) -> None:
    class Feed:
        def __init__(self) -> None:
            self.on = False
            self.started: tuple[Any, ...] = ()

        def start(self, *args: Any) -> None:
            self.on, self.started = True, args

        def stop(self) -> None:
            self.on = False

        def is_on(self) -> bool:
            return self.on

    popens: list[Any] = []
    feed = Feed()
    cam = CameraController(
        "adb",
        scrcpy=None,
        obs_dir=tmp_path,
        popen=lambda *a, **k: popens.append(a),
        run=lambda *a, **k: subprocess.CompletedProcess(a, 0, "", ""),
        feed=feed,  # type: ignore[arg-type]
        obs_home=tmp_path / "home",
    )
    assert cam.available and cam.name == "Vega (teléfono)"
    cam.adjust(torch=True, zoom=2)
    cam.start("back")
    assert cam.is_on() and feed.started == ("back", "1280x720", 180, 2.0, True)
    assert popens == []  # ni scrcpy ni OBS
    cam.stop()
    assert not cam.is_on()
