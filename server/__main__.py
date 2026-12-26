"""Arranque: `uv run python -m server`."""

from __future__ import annotations

import functools
import logging
import sys
import threading

import uvicorn

from server.app import create_app
from server.core.car import CarConfig
from server.core.config import ROOT, ConfigError, Settings, load_settings
from server.core.logs import setup_logging
from server.core.maintenance import Maintenance
from server.core.token import load_or_create_token
from server.device.camera import CameraController, find_scrcpy
from server.device.media import MediaWatcher
from server.device.notifications import NotificationReader
from server.device.usb import UsbWatcher, find_adb
from server.device.vcam import make_feed
from server.device.wake import detect as wake_target
from server.speech.base import SttUnavailable
from server.speech.tts import KokoroTTS, PiperTTS, TtsUnavailable, VoiceRouter
from server.speech.whisper import WhisperSTT
from server.tools.actions import ACTIONS_FILE, ActionConfigError, ActionRunner, load_actions, only_installed
from server.tools.app_icons import AppIcons
from server.tools.windows import WindowsExecutor

log = logging.getLogger("server")


def build_stt(settings: Settings) -> WhisperSTT:
    s = settings.speech
    stt = WhisperSTT(
        s.stt_model,
        s.stt_device,
        s.stt_compute,
        settings.assistant.language,
        s.models_path,
    )

    # Se carga en segundo plano: el servidor atiende ya mientras tanto, y la primera
    # frase hablada no tiene que esperar a que el modelo se cargue.
    def warm() -> None:
        try:
            stt.warmup()
        except SttUnavailable as exc:
            log.error("%s", exc)

    threading.Thread(target=warm, name="stt-warmup", daemon=True).start()
    return stt


def build_tts(settings: Settings) -> VoiceRouter | None:
    s = settings.speech
    if not s.tts_enabled:
        return None
    prefs = ROOT / "data" / "prefs.json"
    tts = VoiceRouter(
        KokoroTTS(ROOT / "models" / "kokoro", speed=s.tts_speed, accent=s.tts_accent),
        PiperTTS(s.voices_path, "es_MX-claude-high", prefs),
        s.tts_voice,
        prefs,
    )
    if not tts.voices():
        log.warning("No hay voces en %s: el asistente responderá solo por escrito", s.voices_path)
        return None

    def warm() -> None:
        try:
            tts.warmup()
        except TtsUnavailable as exc:
            log.error("%s", exc)

    threading.Thread(target=warm, name="tts-warmup", daemon=True).start()
    return tts


def build_usb_watcher(settings: Settings, token: str) -> UsbWatcher | None:
    d = settings.device
    if not d.usb_watcher:
        return None
    adb = d.adb_path or find_adb()
    if not adb:
        log.warning("No encuentro adb: el teléfono no se enlazará solo por USB")
        return None
    watcher = UsbWatcher(
        adb,
        settings.server.port,
        token,
        open_app=d.open_app_on_connect,
        memory_file=ROOT / "data" / "telefono.txt",
    )
    watcher.start()
    log.info("Vigilante USB activo (%s)", adb)
    return watcher


def main() -> int:
    try:
        settings = load_settings()
    except ConfigError as exc:
        print(f"Error de configuración: {exc}", file=sys.stderr)
        return 2
    setup_logging(settings.logging)
    maintenance = Maintenance(ollama_url=settings.llm.url)
    try:
        loaded = load_actions()
    except ActionConfigError as exc:
        # Un actions.toml a medias (corte de luz al guardar) no debe dejar a Vega sin arrancar:
        # se prueba la última copia buena y, si tampoco vale, se arranca sin botones y se dice bien claro.
        log.error("Error en los botones (%s). Se prueba la última copia buena.", exc)
        print(f"Error en los botones: {exc}", file=sys.stderr)
        try:
            loaded = load_actions(ACTIONS_FILE.with_suffix(".toml.bak"))
        except ActionConfigError:
            log.error(
                "Tampoco vale la copia: Vega arranca sin botones hasta que se arregle config/actions.toml"
            )
            loaded = []
    actions = ActionRunner(only_installed(loaded), WindowsExecutor(maintenance))
    log.info("Panel con %d botones", len(actions.actions))
    stt = build_stt(settings)
    # Que Whisper escriba bien los nombres de las apps y botones del panel.
    stt.set_vocabulary([a.label for a in actions.actions])
    token = load_or_create_token()
    usb = build_usb_watcher(settings, token)
    cam = settings.camera
    adb = settings.device.adb_path or find_adb() or "adb"
    # La cámara propia «Vega (teléfono)», si está instalada; si no, la de OBS.
    feed = make_feed(adb, find_scrcpy()) if cam.enabled and cam.backend != "obs" else None
    if feed is not None:
        log.info("Cámara: la propia «Vega (teléfono)», sin OBS")
    camera = (
        CameraController(
            adb, rotate=cam.rotate, size=cam.size, facing=cam.facing, keep_obs=cam.keep_obs, feed=feed
        )
        if cam.enabled
        else None
    )
    uvicorn.run(
        create_app(
            settings,
            token=token,
            stt=stt,
            actions=actions,
            tts=build_tts(settings),
            phone=usb.status if usb else None,
            phone_battery=usb.battery if usb else (lambda: None),
            app_icons=AppIcons(actions.actions, ROOT / "data" / "icons"),
            media=MediaWatcher(),
            notifications=NotificationReader(),
            car=CarConfig(known_actions={a.id for a in actions.actions}),
            maintenance=maintenance,
            follow_gpu=True,
            camera=camera,
            wake=functools.cache(wake_target),
        ),
        host=settings.server.host,
        port=settings.server.port,
        log_config=None,
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
