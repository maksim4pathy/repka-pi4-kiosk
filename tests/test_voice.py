from __future__ import annotations

import json
import os
import tempfile
import threading
import unittest
import urllib.request
from http.server import ThreadingHTTPServer
from pathlib import Path
from unittest.mock import patch

from voice.vosk_listener import (
    VoiceError,
    VoskHandler,
    clamp_seconds,
    detect_device,
    find_model,
    normalize_text,
)


class FakeEngine:
    seconds = 4
    model_path = "/tmp/model"
    device = "test"

    def health(self) -> dict:
        return {
            "status": "ok",
            "model": self.model_path,
            "device": self.device,
            "seconds": self.seconds,
        }

    def listen(self, seconds=None) -> str:
        return "привет"


class VoiceHelpersTest(unittest.TestCase):
    def test_normalize_text(self) -> None:
        self.assertEqual(normalize_text("  Иванов   Иван \n"), "Иванов Иван")
        self.assertEqual(normalize_text(None), "")

    def test_clamp_seconds(self) -> None:
        self.assertEqual(clamp_seconds(4), 4)
        self.assertEqual(clamp_seconds(0), 1)
        self.assertEqual(clamp_seconds(99), 10)
        self.assertEqual(clamp_seconds("bad", 4), 4)

    def test_find_model_accepts_directory(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            self.assertEqual(find_model(tmp), str(Path(tmp).resolve()))

    def test_find_model_rejects_missing_path(self) -> None:
        with self.assertRaises(VoiceError):
            find_model("/path/that/does/not/exist")

    def test_detect_device_uses_env(self) -> None:
        with patch.dict(os.environ, {"VOSK_DEVICE": "plughw:9,0"}):
            self.assertEqual(detect_device(), "plughw:9,0")


class VoiceHttpTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        VoskHandler.engine = FakeEngine()
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), VoskHandler)
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()
        cls.base = f"http://127.0.0.1:{cls.server.server_port}"

    @classmethod
    def tearDownClass(cls) -> None:
        cls.server.shutdown()
        cls.server.server_close()
        VoskHandler.engine = None

    def test_health(self) -> None:
        with urllib.request.urlopen(f"{self.base}/health", timeout=3) as response:
            data = json.loads(response.read().decode("utf-8"))
            self.assertEqual(response.status, 200)
            self.assertEqual(data["status"], "ok")
            self.assertEqual(response.headers["Access-Control-Allow-Origin"], "*")

    def test_listen(self) -> None:
        request = urllib.request.Request(f"{self.base}/listen?seconds=3", method="POST")
        with urllib.request.urlopen(request, timeout=3) as response:
            data = json.loads(response.read().decode("utf-8"))
            self.assertEqual(response.status, 200)
            self.assertEqual(data["text"], "привет")
            self.assertEqual(data["seconds"], 3)

    def test_options_cors(self) -> None:
        request = urllib.request.Request(f"{self.base}/listen", method="OPTIONS")
        with urllib.request.urlopen(request, timeout=3) as response:
            self.assertEqual(response.status, 204)
            self.assertIn("POST", response.headers["Access-Control-Allow-Methods"])


if __name__ == "__main__":
    unittest.main()
