"""Talking to an Android emulator over ADB: screenshots and input."""
from __future__ import annotations

import logging
import subprocess
from typing import Protocol

import cv2
import numpy as np

log = logging.getLogger(__name__)


class Device(Protocol):
    """Anything that can give a screenshot and accept taps (real or fake)."""

    def screenshot(self) -> np.ndarray: ...
    def tap(self, x: int, y: int) -> None: ...
    def swipe(self, x1: int, y1: int, x2: int, y2: int, ms: int = 300) -> None: ...


class AdbError(RuntimeError):
    pass


class AdbDevice:
    """A single emulator instance, addressed by its ADB serial (e.g. 127.0.0.1:5555)."""

    def __init__(self, serial: str, adb: str = "adb", timeout: float = 15.0):
        self.serial = serial
        self.adb = adb
        self.timeout = timeout

    def _run(self, *args: str, serial: bool = True) -> bytes:
        cmd = [self.adb]
        if serial:
            cmd += ["-s", self.serial]
        cmd += list(args)
        try:
            out = subprocess.run(cmd, capture_output=True, timeout=self.timeout, check=True)
        except FileNotFoundError as e:
            raise AdbError(f"adb not found ({self.adb}); install Android platform-tools") from e
        except subprocess.TimeoutExpired as e:
            raise AdbError(f"adb timed out: {' '.join(cmd)}") from e
        except subprocess.CalledProcessError as e:
            raise AdbError(f"adb failed: {' '.join(cmd)}: {e.stderr.decode(errors='replace').strip()}") from e
        return out.stdout

    def connect(self) -> None:
        if ":" in self.serial:
            out = self._run("connect", self.serial, serial=False).decode(errors="replace")
            if "connected" not in out:
                raise AdbError(f"could not connect to {self.serial}: {out.strip()}")
        state = self._run("get-state").decode().strip()
        if state != "device":
            raise AdbError(f"{self.serial} is '{state}', expected 'device'")
        log.info("connected to %s", self.serial)

    def screenshot(self) -> np.ndarray:
        raw = self._run("exec-out", "screencap", "-p")
        img = cv2.imdecode(np.frombuffer(raw, np.uint8), cv2.IMREAD_COLOR)
        if img is None:
            raise AdbError("screenshot could not be decoded")
        return img

    def tap(self, x: int, y: int) -> None:
        self._run("shell", "input", "tap", str(int(x)), str(int(y)))

    def swipe(self, x1: int, y1: int, x2: int, y2: int, ms: int = 300) -> None:
        self._run("shell", "input", "swipe", *(str(int(v)) for v in (x1, y1, x2, y2, ms)))

    def long_press(self, x: int, y: int, ms: int = 800) -> None:
        self.swipe(x, y, x, y, ms)

    def size(self) -> tuple[int, int]:
        out = self._run("shell", "wm", "size").decode()
        # "Physical size: 1280x720" (+ maybe "Override size: ...", last one wins)
        w, h = out.strip().splitlines()[-1].split(":")[-1].strip().split("x")
        return int(w), int(h)
