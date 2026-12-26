"""`SpeechToText` con faster-whisper (CTranslate2) y el filtro de voz Silero VAD que trae incluido."""

from __future__ import annotations

import gc
import logging
import os
import sys
import threading
import time
from pathlib import Path
from typing import TYPE_CHECKING

import numpy as np

from server.speech.base import BYTES_PER_SAMPLE, SAMPLE_RATE, SttUnavailable, Transcript

if TYPE_CHECKING:
    from faster_whisper import WhisperModel

log = logging.getLogger(__name__)


def enable_cuda_dlls() -> None:
    """En Windows, hace visibles las DLL de CUDA instaladas como paquetes de pip (nvidia-*)."""
    if sys.platform != "win32":
        return
    import site

    for base in site.getsitepackages():
        nvidia = Path(base) / "nvidia"
        if not nvidia.is_dir():
            continue
        for bin_dir in nvidia.glob("*/bin"):
            os.add_dll_directory(str(bin_dir))
            os.environ["PATH"] = f"{bin_dir}{os.pathsep}{os.environ['PATH']}"


class WhisperSTT:
    def __init__(
        self,
        model: str,
        device: str,
        compute_type: str,
        language: str,
        download_root: Path,
        cpu_threads: int = 8,
        hotwords: str | None = None,
    ) -> None:
        # Palabras que Whisper debe esperar. OJO: con el nombre del asistente como pista,
        # Whisper tiende a OMITIRLO al principio de la frase («Vega, ¿…?» → «¿…?»), así que
        # no se usa para el nombre; la tolerancia está en listener.sounds_like_name.
        self._hotwords = hotwords
        self._prompt: str | None = None
        self._model_name = model
        self._device = device
        self._compute_type = compute_type
        self._language = language
        self._download_root = download_root
        self._cpu_threads = cpu_threads
        self._model: WhisperModel | None = None
        self._lock = threading.Lock()

    @property
    def name(self) -> str:
        return f"whisper-{self._model_name} ({self._device})"

    def _load(self) -> WhisperModel:
        if self._model is not None:
            return self._model
        enable_cuda_dlls()
        from faster_whisper import WhisperModel

        start = time.perf_counter()
        try:
            self._model = self._create(WhisperModel, self._device, self._compute_type)
            self._model.transcribe(np.zeros(SAMPLE_RATE // 2, dtype=np.float32), language=self._language)
        except (RuntimeError, ValueError) as exc:
            if self._device == "cpu":
                raise SttUnavailable(f"No pude cargar el reconocimiento de voz: {exc}") from exc
            # Sin GPU (o sin librerías de CUDA): funciona igual en CPU, más despacio.
            log.warning("Whisper no arranca en %s (%s); uso la CPU", self._device, exc)
            self._device = "cpu"
            self._model = self._create(WhisperModel, "cpu", "int8")
        log.info("Voz a texto lista: %s en %.1f s", self.name, time.perf_counter() - start)
        return self._model

    def _create(self, cls: type[WhisperModel], device: str, compute_type: str) -> WhisperModel:
        def build(local_only: bool) -> WhisperModel:
            return cls(
                self._model_name,
                device=device,
                compute_type=compute_type,
                cpu_threads=self._cpu_threads,
                download_root=str(self._download_root),
                local_files_only=local_only,
            )

        # Primero el modelo ya descargado: así se arranca sin internet.
        try:
            return build(local_only=True)
        except (OSError, ValueError):
            log.info("Descargando el modelo de voz %s (solo la primera vez)…", self._model_name)
            return build(local_only=False)

    def place(self, model: str, device: str, compute_type: str) -> None:
        """Cambia de modelo o de sitio (gráfica ↔ procesador). Espera a que termine la transcripción en curso;
        el modelo nuevo se carga en cuanto se pide (o con `warmup`)."""
        with self._lock:
            if (model, device, compute_type) == (self._model_name, self._device, self._compute_type):
                return
            self._model_name, self._device, self._compute_type = model, device, compute_type
            self._model = None
        gc.collect()  # que el modelo anterior suelte ya el vídeo
        log.info("Voz a texto pasa a %s", self.name)

    def set_vocabulary(self, words: list[str]) -> None:
        """Palabras que suelen salir en las órdenes (las apps y botones del panel): se le dan a Whisper
        como una frase de ejemplo para que las escriba bien («Discord», no «disco»). El nombre del asistente
        no va: con él como pista, Whisper se lo come al principio de la frase."""
        seen: list[str] = []
        for w in words:
            w = w.strip()
            if w and w.lower() not in {x.lower() for x in seen}:
                seen.append(w)
        # Corta: una pista larga hace a Whisper más lento y a veces la repite.
        example = "Abre " + ", ".join(seen[:30]) + ". Pon un temporizador. Recuérdame."
        self._prompt = example if seen else None

    def warmup(self) -> None:
        with self._lock:
            self._load()

    def transcribe(self, pcm16: bytes) -> Transcript:
        audio = np.frombuffer(pcm16, dtype=np.int16).astype(np.float32) / 32768.0
        seconds = len(pcm16) / (SAMPLE_RATE * BYTES_PER_SAMPLE)
        with self._lock:
            model = self._load()
            start = time.perf_counter()
            segments, _ = model.transcribe(
                audio,
                language=self._language,
                beam_size=1,
                vad_filter=True,  # Silero VAD: quita los silencios y evita «inventar» texto en ellos
                condition_on_previous_text=False,
                hotwords=self._hotwords,
                initial_prompt=self._prompt,
                # Un solo intento: con audio ruidoso, Whisper reintentaba hasta 6 veces con más
                # «temperatura» y una frase de 4 s tardaba 7 s. Mejor rápido que perfecto.
                temperature=0.0,
                without_timestamps=True,
                # Tope de palabras según la duración (~5 palabras/s habladas): corta las
                # repeticiones sin fin que Whisper a veces genera con ruido.
                max_new_tokens=int(seconds * 10) + 20,
            )
            parts = list(segments)
            text = " ".join(s.text.strip() for s in parts).strip()
            elapsed = time.perf_counter() - start
        confidence = confidence_of(parts)
        log.info("Transcripción: %.1f s de audio en %.2f s (seguridad %.2f)", seconds, elapsed, confidence)
        return Transcript(text=text, audio_seconds=seconds, elapsed_seconds=elapsed, confidence=confidence)


def confidence_of(segments: list) -> float:
    """La seguridad de una transcripción: la probabilidad media por palabra (de `avg_logprob`, pesada por lo
    que dura cada trozo), y casi nada si Whisper cree que ahí no había voz."""
    if not segments:
        return 0.0
    total = sum(max(s.end - s.start, 0.1) for s in segments)
    logp = sum(s.avg_logprob * max(s.end - s.start, 0.1) for s in segments) / total
    sure = float(np.exp(logp))
    if max(s.no_speech_prob for s in segments) > 0.6:
        sure *= 0.3
    return round(min(1.0, sure), 3)
