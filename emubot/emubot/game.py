"""What the script can see and do on the game screen, built on vision + a Device."""
from __future__ import annotations

import json
import logging
import time
from pathlib import Path
from typing import Callable, TypeVar

import numpy as np

from .adb import Device
from .vision import (
    Match,
    Rect,
    TemplateLibrary,
    colour_fraction,
    colour_mask,
    find_blobs,
    find_template,
    find_templates,
    frame_diff,
)

log = logging.getLogger(__name__)
T = TypeVar("T")


class Clock:
    """Real time. Tests swap in a fake one so waits finish instantly."""

    def now(self) -> float:
        return time.monotonic()

    def sleep(self, seconds: float) -> None:
        time.sleep(seconds)


def load_config(path: str | Path) -> dict:
    with open(path, encoding="utf-8") as f:
        return json.load(f)


class Timeout(Exception):
    pass


class Game:
    def __init__(self, device: Device, config: dict, templates: TemplateLibrary, clock: Clock | None = None):
        self.device = device
        self.cfg = config
        self.templates = templates
        self.clock = clock or Clock()
        self.img: np.ndarray | None = None
        self.r = {k: Rect.of(v) for k, v in config["regions"].items()}
        t = config.get("timing", {})
        self.poll = t.get("poll", 0.4)
        self.tap_settle = t.get("tap_settle", 0.6)
        self.still_diff = t.get("still_diff", 2.0)
        self.still_frames = t.get("still_frames", 3)

    # ---- screen -------------------------------------------------------
    def refresh(self) -> np.ndarray:
        self.img = self.device.screenshot()
        return self.img

    @property
    def frame(self) -> np.ndarray:
        return self.img if self.img is not None else self.refresh()

    # ---- input --------------------------------------------------------
    def tap(self, x: int, y: int, settle: float | None = None) -> None:
        log.debug("tap %d,%d", x, y)
        self.device.tap(int(x), int(y))
        self.clock.sleep(self.tap_settle if settle is None else settle)
        self.img = None  # the screen has changed; next read takes a new screenshot

    def tap_rect(self, rect: Rect, settle: float | None = None) -> None:
        self.tap(*rect.center, settle=settle)

    def long_press(self, x: int, y: int, ms: int = 800) -> None:
        self.device.swipe(x, y, x, y, ms)
        self.clock.sleep(self.tap_settle)
        self.img = None

    # ---- waiting ------------------------------------------------------
    def wait_until(self, check: Callable[[], T], timeout: float, what: str = "condition") -> T:
        """Take screenshots until check() returns something truthy; raise Timeout otherwise."""
        end = self.clock.now() + timeout
        while True:
            self.refresh()
            result = check()
            if result:
                return result
            if self.clock.now() >= end:
                raise Timeout(f"timed out after {timeout:.0f}s waiting for {what}")
            self.clock.sleep(self.poll)

    def wait_until_still(self, region: Rect | None = None, timeout: float = 20.0) -> None:
        """Wait until `region` (default: minimap) stops changing, i.e. the player stopped walking."""
        region = region or self.r["minimap"]
        prev = self.refresh()
        calm = 0
        end = self.clock.now() + timeout
        while calm < self.still_frames:
            if self.clock.now() >= end:
                raise Timeout("player did not stop moving")
            self.clock.sleep(self.poll)
            cur = self.refresh()
            calm = calm + 1 if frame_diff(prev, cur, region) < self.still_diff else 0
            prev = cur

    # ---- templates ----------------------------------------------------
    def tpl(self, key: str) -> np.ndarray:
        name = self.cfg.get("templates", {}).get(key, key)
        return self.templates.get(name)

    def find(self, key: str, region: str | Rect | None = None, threshold: float | None = None) -> Match | None:
        reg = self.r[region] if isinstance(region, str) else region
        th = threshold or self.cfg.get("templates", {}).get("threshold", 0.85)
        return find_template(self.frame, self.tpl(key), reg, th)

    def find_all(self, key: str, region: str | Rect | None = None, threshold: float | None = None) -> list[Match]:
        reg = self.r[region] if isinstance(region, str) else region
        th = threshold or self.cfg.get("templates", {}).get("threshold", 0.85)
        return find_templates(self.frame, self.tpl(key), reg, th)

    # ---- inventory ----------------------------------------------------
    def inventory_slots(self) -> list[Rect]:
        inv = self.cfg["inventory"]
        g = Rect.of(inv["grid"])
        cols, rows = inv["cols"], inv["rows"]
        sw, sh = g.w / cols, g.h / rows
        pad_x, pad_y = int(sw * 0.15), int(sh * 0.15)
        return [
            Rect(int(g.x + c * sw) + pad_x, int(g.y + r * sh) + pad_y, int(sw) - 2 * pad_x, int(sh) - 2 * pad_y)
            for r in range(rows)
            for c in range(cols)
        ]

    def slot_filled(self, slot: Rect) -> bool:
        inv = self.cfg["inventory"]
        empty = colour_fraction(self.frame, slot, inv["empty_bgr"], inv["empty_tol"])
        return (1.0 - empty) >= inv["filled_min_fraction"]

    def inventory_count(self) -> int:
        return sum(self.slot_filled(s) for s in self.inventory_slots())

    def inventory_full(self) -> bool:
        return self.inventory_count() >= self.cfg["inventory"]["cols"] * self.cfg["inventory"]["rows"]

    # ---- combat / NPCs ------------------------------------------------
    def find_cows(self) -> list[Rect]:
        c = self.cfg["cow"]
        blobs = find_blobs(self.frame, c["hsv"], self.r["game_view"], min_area=c["min_area"])
        player = self.r["player"]
        return [
            b for b in blobs
            if b.area <= c.get("max_area", 10**9) and not player.contains(*b.center)
        ]

    def hp_bar_visible(self, region: str | Rect = "player_area") -> bool:
        """True if a health bar (green/red strip) shows near the player, i.e. we're fighting."""
        reg = self.r[region] if isinstance(region, str) else region
        hb = self.cfg["hp_bar"]
        bars = find_blobs(self.frame, hb["green_hsv"] + hb["red_hsv"], reg, min_area=hb["min_area"], close_px=0)
        return any(b.w >= 2 * b.h for b in bars)  # bars are wide and flat

    def hp_fraction(self) -> float:
        """How full the hitpoints orb is (0-1), from the height of its red fill."""
        orb = self.r["hp_orb"]
        mask = colour_mask(orb.crop(self.frame), self.cfg["hp_orb"]["fill_hsv"])
        rows = (mask > 0).mean(axis=1) > 0.2
        if not rows.any():
            return 0.0
        top = int(np.argmax(rows))
        return float((len(rows) - top) / len(rows))
