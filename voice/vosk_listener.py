#!/usr/bin/env python3
"""Локальный HTTP-сервис Vosk для киоска.

Слушает только 127.0.0.1:2700, по POST /listen записывает несколько секунд
с микрофона через arecord, распознаёт русской моделью Vosk и возвращает
JSON {"text": "..."}. Страница киоска обращается к нему через fetch.

Запускается как systemd-служба vosk-listener.service.
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import wave
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, urlparse

SAMPLE_RATE = 16000
DEFAULT_SECONDS = 4
MAX_SECONDS = 10
DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 2700
FALLBACK_DEVICE = "plughw:0,0"
USB_MIC_DEVICE = "plughw:CARD=Microphone,DEV=0"


class VoiceError(RuntimeError):
    """Ошибка записи/распознавания."""


class VoiceBusy(VoiceError):
    """Микрофон уже занят другим запросом."""


def load_vosk() -> Any:
    try:
        import vosk  # type: ignore[import-not-found]
    except ImportError as error:
        raise VoiceError(
            "Модуль vosk не установлен. Выполните: "
            "sudo apt-get install -y python3-module-vosk"
        ) from error
    vosk.SetLogLevel(-1)
    return vosk


def normalize_text(text: Any) -> str:
    return " ".join(str(text or "").split())


def clamp_seconds(value: Any, default: int = DEFAULT_SECONDS) -> int:
    try:
        seconds = int(value)
    except (TypeError, ValueError):
        return default
    return max(1, min(seconds, MAX_SECONDS))


def detect_device() -> str:
    """Выбирает USB-микрофон по имени, иначе оставляет plughw:0,0."""
    env_device = os.environ.get("VOSK_DEVICE")
    if env_device:
        return env_device

    arecord = shutil.which("arecord")
    if arecord:
        try:
            completed = subprocess.run(
                [arecord, "-l"],
                capture_output=True,
                text=True,
                timeout=3,
                check=False,
            )
            if "Microphone" in (completed.stdout or ""):
                return USB_MIC_DEVICE
        except (OSError, subprocess.SubprocessError):
            pass
    return FALLBACK_DEVICE


def find_model(explicit: str | None = None) -> str:
    """Находит каталог русской модели Vosk."""
    candidates: list[str] = []

    if explicit:
        path = Path(explicit).expanduser()
        if not path.is_dir():
            raise VoiceError(f"Каталог модели не найден: {path}")
        candidates.append(str(path))
    else:
        env_model = os.environ.get("VOSK_MODEL")
        if env_model:
            candidates.append(env_model)

        patterns = (
            "/usr/share/vosk-api/models/vosk-model-small-ru",
            "/usr/share/vosk-api/models/vosk-model-small-ru-*",
            "/usr/share/vosk*/vosk-model-small-ru*",
            "/opt/vosk/vosk-model-small-ru*",
        )
        for pattern in patterns:
            candidates.extend(sorted(glob.glob(pattern)))

    seen: set[str] = set()
    for candidate in candidates:
        path = Path(candidate).expanduser().resolve()
        if str(path) in seen:
            continue
        seen.add(str(path))
        if path.is_dir():
            return str(path)

    raise VoiceError(
        "Не найдена модель vosk-model-small-ru. Установите её: "
        "sudo apt-get install -y vosk-model-small-ru, затем проверьте "
        "ls -d /usr/share/vosk*/vosk-model-small-ru*"
    )


def recognize_wav(model: Any, wav_path: str) -> str:
    vosk = load_vosk()
    with wave.open(wav_path, "rb") as wav_file:
        channels = wav_file.getnchannels()
        sample_width = wav_file.getsampwidth()
        frame_rate = wav_file.getframerate()
        if channels != 1 or sample_width != 2 or frame_rate != SAMPLE_RATE:
            raise VoiceError(
                f"Ожидался WAV 16 кГц, моно, 16 бит; получено "
                f"{frame_rate} Гц, каналов {channels}, байт {sample_width}"
            )

        recognizer = vosk.KaldiRecognizer(model, SAMPLE_RATE)
        recognizer.SetWords(False)
        while True:
            data = wav_file.readframes(4000)
            if not data:
                break
            recognizer.AcceptWaveform(data)

    result = json.loads(recognizer.FinalResult())
    return normalize_text(result.get("text", ""))


class VoiceEngine:
    def __init__(self, model_path: str, device: str, seconds: int) -> None:
        self.model_path = model_path
        self.device = device
        self.seconds = clamp_seconds(seconds)
        self._vosk = load_vosk()
        self.model = self._vosk.Model(model_path)
        self._lock = threading.Lock()

    def listen(self, seconds: int | None = None) -> str:
        arecord = shutil.which("arecord")
        if not arecord:
            raise VoiceError("Не найдена команда arecord (пакет alsa-utils)")

        duration = clamp_seconds(seconds, self.seconds)
        if not self._lock.acquire(blocking=False):
            raise VoiceBusy("Микрофон уже занят другим запросом")

        wav_path: str | None = None
        try:
            file_descriptor, wav_path = tempfile.mkstemp(prefix="vosk-", suffix=".wav")
            os.close(file_descriptor)
            command = [
                arecord,
                "-q",
                "-D",
                self.device,
                "-f",
                "S16_LE",
                "-r",
                str(SAMPLE_RATE),
                "-c",
                "1",
                "-d",
                str(duration),
                "-t",
                "wav",
                wav_path,
            ]
            try:
                completed = subprocess.run(
                    command,
                    capture_output=True,
                    text=True,
                    timeout=duration + 10,
                    check=False,
                )
            except subprocess.TimeoutExpired as error:
                raise VoiceError("arecord не успел записать звук") from error

            if completed.returncode != 0:
                detail = (completed.stderr or completed.stdout or "").strip()
                raise VoiceError(
                    "Не удалось записать звук с микрофона"
                    + (f": {detail}" if detail else "")
                )

            return recognize_wav(self.model, wav_path)
        finally:
            self._lock.release()
            if wav_path:
                try:
                    os.unlink(wav_path)
                except OSError:
                    pass

    def health(self) -> dict[str, Any]:
        return {
            "status": "ok",
            "service": "vosk-listener",
            "model": self.model_path,
            "device": self.device,
            "seconds": self.seconds,
            "sample_rate": SAMPLE_RATE,
        }


class VoskHandler(BaseHTTPRequestHandler):
    server_version = "VoskKiosk/1.0"
    protocol_version = "HTTP/1.1"
    engine: VoiceEngine | None = None

    def _cors(self) -> None:
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        self.send_header("Access-Control-Allow-Private-Network", "true")
        self.send_header("Access-Control-Max-Age", "86400")

    def _send_json(self, status_code: int, payload: dict[str, Any]) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status_code)
        self._cors()
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self) -> None:  # noqa: N802
        self.send_response(204)
        self._cors()
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self) -> None:  # noqa: N802
        path = urlparse(self.path).path
        if path not in {"/", "/health"}:
            self._send_json(404, {"detail": "Не найдено"})
            return
        if not self.engine:
            self._send_json(503, {"detail": "Модель ещё не загружена"})
            return
        self._send_json(200, self.engine.health())

    def do_POST(self) -> None:  # noqa: N802
        length = self.headers.get("Content-Length", "0")
        if length and length.isdigit() and int(length) > 0:
            self.rfile.read(int(length))

        path = urlparse(self.path).path
        if path != "/listen":
            self._send_json(404, {"detail": "Не найдено"})
            return
        if not self.engine:
            self._send_json(503, {"detail": "Модель ещё не загружена"})
            return

        query = parse_qs(urlparse(self.path).query)
        seconds = clamp_seconds(
            query.get("seconds", [self.engine.seconds])[0], self.engine.seconds
        )

        try:
            text = self.engine.listen(seconds)
        except VoiceBusy as error:
            self._send_json(409, {"detail": str(error)})
            return
        except VoiceError as error:
            self._send_json(503, {"detail": str(error)})
            return
        except Exception as error:  # pragma: no cover - защита от неожиданного
            print(f"vosk-listener: unexpected error: {error}", file=sys.stderr, flush=True)
            self._send_json(500, {"detail": "Внутренняя ошибка распознавания"})
            return

        self._send_json(200, {"text": text, "seconds": seconds})


def list_devices() -> int:
    arecord = shutil.which("arecord")
    if not arecord:
        print("arecord не найден: установите пакет alsa-utils", file=sys.stderr)
        return 1
    completed = subprocess.run([arecord, "-l"], capture_output=True, text=True, check=False)
    if completed.stdout:
        print(completed.stdout.rstrip())
    if completed.stderr:
        print(completed.stderr.rstrip(), file=sys.stderr)
    return completed.returncode


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Vosk HTTP listener для киоска")
    parser.add_argument("--model", help="каталог модели Vosk")
    parser.add_argument(
        "--device",
        default=detect_device(),
        help="ALSA-устройство для arecord (по умолчанию USB-микрофон или plughw:0,0)",
    )
    parser.add_argument(
        "--seconds",
        type=int,
        default=int(os.environ.get("VOSK_SECONDS", DEFAULT_SECONDS)),
        help="длительность записи, 1–10 секунд",
    )
    parser.add_argument("--host", default=os.environ.get("VOSK_HOST", DEFAULT_HOST))
    parser.add_argument(
        "--port", type=int, default=int(os.environ.get("VOSK_PORT", DEFAULT_PORT))
    )
    parser.add_argument("--check", action="store_true", help="загрузить модель и выйти")
    parser.add_argument("--file", help="распознать готовый WAV и выйти")
    parser.add_argument(
        "--list-devices", action="store_true", help="показать устройства arecord -l"
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)

    if args.list_devices:
        return list_devices()

    try:
        model_path = find_model(args.model)
    except VoiceError as error:
        print(f"vosk-listener: {error}", file=sys.stderr)
        return 1

    try:
        engine = VoiceEngine(model_path, args.device, args.seconds)
    except VoiceError as error:
        print(f"vosk-listener: {error}", file=sys.stderr)
        return 1
    except Exception as error:
        print(f"vosk-listener: не удалось загрузить модель: {error}", file=sys.stderr)
        return 1

    if args.check:
        print(json.dumps(engine.health(), ensure_ascii=False))
        return 0

    if args.file:
        try:
            text = recognize_wav(engine.model, args.file)
        except (VoiceError, OSError, wave.Error) as error:
            print(f"vosk-listener: {error}", file=sys.stderr)
            return 1
        except Exception as error:
            print(f"vosk-listener: ошибка распознавания: {error}", file=sys.stderr)
            return 1
        print(json.dumps({"text": text}, ensure_ascii=False))
        return 0

    VoskHandler.engine = engine
    server = ThreadingHTTPServer((args.host, args.port), VoskHandler)
    server.daemon_threads = True
    print(
        f"vosk-listener: http://{args.host}:{args.port} "
        f"model={model_path} device={args.device}",
        flush=True,
    )
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
