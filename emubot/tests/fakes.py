"""Synthetic game screens and a fake emulator, so the bot logic can be tested without ADB."""
from __future__ import annotations

from pathlib import Path

import cv2
import numpy as np

from emubot.game import Game, load_config
from emubot.vision import Rect, TemplateLibrary

ROOT = Path(__file__).resolve().parents[1]
CONFIG = load_config(ROOT / "config" / "default.json")

GRASS = (40, 110, 60)
WHITE = (255, 255, 255)
GREEN_BAR = (0, 255, 0)
RED = (0, 0, 255)


def hide_sprite() -> np.ndarray:
    """A small patterned image standing in for the cowhide sprite."""
    img = np.zeros((20, 24, 3), np.uint8)
    img[:] = (200, 60, 30)  # blue-ish
    img[::4, :] = (30, 200, 230)  # yellow stripes
    img[:, ::6] = (30, 200, 230)
    return img


class FakeClock:
    def __init__(self):
        self.t = 0.0

    def now(self):
        return self.t

    def sleep(self, s):
        self.t += s


def blank_screen(cfg=CONFIG) -> np.ndarray:
    img = np.zeros((720, 1280, 3), np.uint8)
    img[:] = GRASS
    g = Rect.of(cfg["inventory"]["grid"])
    img[g.y : g.y + g.h, g.x : g.x + g.w] = cfg["inventory"]["empty_bgr"]
    return img


def draw_cow(img, cx, cy):
    cv2.ellipse(img, (cx, cy), (26, 18), 0, 0, 360, WHITE, -1)


def draw_hp_bar(img):
    cv2.rectangle(img, (622, 318), (652, 323), GREEN_BAR, -1)


def draw_hp_orb(img, fraction=1.0, cfg=CONFIG):
    r = Rect.of(cfg["regions"]["hp_orb"])
    filled = int(r.h * fraction)
    if filled:
        img[r.y + r.h - filled : r.y + r.h, r.x : r.x + r.w] = RED


def fill_slots(img, n, game: Game):
    sprite = hide_sprite()
    for s in game.inventory_slots()[:n]:
        sp = cv2.resize(sprite, (s.w, s.h))
        img[s.y : s.y + s.h, s.x : s.x + s.w] = sp


class CowWorld:
    """A tiny simulated cow field. Tap a cow to fight it; it dies after a few screenshots and
    drops a hide next to the player; tap the hide to pick it up."""

    FIGHT_FRAMES = 3
    HIDE_AT = (700, 430)

    def __init__(self, cfg=CONFIG, hp=1.0):
        self.cfg = cfg
        self.cows = [(300, 200), (820, 520), (200, 560)]
        self.fight = 0
        self.hide_on_ground = False
        self.inventory = 0
        self.hp = hp
        self.taps: list[tuple[int, int]] = []
        self._game_for_layout = Game(self, cfg, TemplateLibrary("unused"))

    def screenshot(self):
        if self.fight:
            self.fight -= 1
            if self.fight == 0:  # the cow died
                self.cows.pop(0)
                self.cows.append((150 + 37 * len(self.taps) % 600, 120))
                self.hide_on_ground = True
        img = blank_screen(self.cfg)
        for c in self.cows:
            draw_cow(img, *c)
        if self.fight:
            draw_hp_bar(img)
        if self.hide_on_ground:
            sp = hide_sprite()
            x, y = self.HIDE_AT
            img[y : y + sp.shape[0], x : x + sp.shape[1]] = sp
        fill_slots(img, self.inventory, self._game_for_layout)
        draw_hp_orb(img, self.hp, self.cfg)
        return img

    def tap(self, x, y):
        self.taps.append((x, y))
        hx, hy = self.HIDE_AT
        if self.hide_on_ground and hx <= x < hx + 24 and hy <= y < hy + 20:
            self.hide_on_ground = False
            self.inventory += 1
            return
        for cx, cy in self.cows:
            if abs(x - cx) <= 26 and abs(y - cy) <= 18 and not self.fight:
                # make the tapped cow the one that dies
                self.cows.remove((cx, cy))
                self.cows.insert(0, (cx, cy))
                self.fight = self.FIGHT_FRAMES
                return

    def swipe(self, *a, **k):
        pass


def make_game(device, cfg=CONFIG) -> Game:
    lib = TemplateLibrary(ROOT / "templates")
    lib.put("cowhide_ground", hide_sprite())
    lib.put("cowhide_inv", hide_sprite())
    return Game(device, cfg, lib, clock=FakeClock())
