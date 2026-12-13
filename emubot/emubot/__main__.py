"""Command line: python -m emubot <command> ...

  check    connect to the emulator, confirm resolution, save a test screenshot
  capture  save a screenshot (for making templates and checking coordinates)
  crop     cut a template out of a screenshot into templates/
  overlay  draw the configured regions and what the bot detects onto a screenshot
  run      run one or more scripts, each until its stop rule
"""
from __future__ import annotations

import argparse
import json
import logging
import sys
import time
from pathlib import Path

import cv2

from .adb import AdbDevice
from .game import Game, load_config
from .runner import Job, Runner
from .script import StopRule
from .scripts import SCRIPTS
from .vision import Rect, TemplateLibrary


class ImageDevice:
    """A 'device' that always shows one saved screenshot (for overlay/offline checks)."""

    def __init__(self, path: str):
        self.img = cv2.imread(path, cv2.IMREAD_COLOR)
        if self.img is None:
            sys.exit(f"could not read image {path}")

    def screenshot(self):
        return self.img.copy()

    def tap(self, x, y):
        pass

    def swipe(self, *a, **k):
        pass


def cmd_check(a) -> None:
    dev = AdbDevice(a.device, a.adb)
    dev.connect()
    w, h = dev.size()
    cfg = load_config(a.config)["screen"]
    ok = (w, h) == (cfg["width"], cfg["height"])
    print(f"resolution {w}x{h} {'OK' if ok else '!! expected %dx%d' % (cfg['width'], cfg['height'])}")
    img = dev.screenshot()
    Path("screens").mkdir(exist_ok=True)
    cv2.imwrite("screens/check.png", img)
    print(f"screenshot {img.shape[1]}x{img.shape[0]} saved to screens/check.png")


def cmd_capture(a) -> None:
    img = AdbDevice(a.device, a.adb).screenshot()
    out = Path(a.out or f"screens/{time.strftime('%Y%m%d-%H%M%S')}.png")
    out.parent.mkdir(parents=True, exist_ok=True)
    cv2.imwrite(str(out), img)
    print(out)


def cmd_crop(a) -> None:
    img = cv2.imread(a.image, cv2.IMREAD_COLOR)
    if img is None:
        sys.exit(f"could not read {a.image}")
    r = Rect.of(a.rect.split(","))
    out = Path(a.templates) / f"{a.name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    cv2.imwrite(str(out), r.crop(img))
    print(f"saved {out} ({r.w}x{r.h})")


def cmd_overlay(a) -> None:
    cfg = load_config(a.config)
    game = Game(ImageDevice(a.image), cfg, TemplateLibrary(a.templates))
    img = game.refresh().copy()
    for name, r in game.r.items():
        cv2.rectangle(img, (r.x, r.y), (r.x + r.w, r.y + r.h), (255, 255, 0), 1)
        cv2.putText(img, name, (r.x + 2, r.y + 12), cv2.FONT_HERSHEY_SIMPLEX, 0.4, (255, 255, 0), 1)
    for s in game.inventory_slots():
        colour = (0, 200, 255) if game.slot_filled(s) else (120, 120, 120)
        cv2.rectangle(img, (s.x, s.y), (s.x + s.w, s.y + s.h), colour, 1)
    for c in game.find_cows():
        cv2.rectangle(img, (c.x, c.y), (c.x + c.w, c.y + c.h), (0, 0, 255), 2)
    for key in ("cowhide_ground", "bank_open", "deposit_inventory"):
        try:
            for m in game.find_all(key):
                r = m.rect
                cv2.rectangle(img, (r.x, r.y), (r.x + r.w, r.y + r.h), (0, 255, 0), 2)
                cv2.putText(img, f"{key} {m.score:.2f}", (r.x, r.y - 3), cv2.FONT_HERSHEY_SIMPLEX, 0.4, (0, 255, 0), 1)
        except FileNotFoundError:
            pass
    out = a.out or str(Path(a.image).with_name(Path(a.image).stem + "_overlay.png"))
    cv2.imwrite(out, img)
    print(f"inventory: {game.inventory_count()}/28 filled | cows found: {len(game.find_cows())} | "
          f"in combat: {game.hp_bar_visible()} | hp orb: {game.hp_fraction():.0%}")
    print(f"saved {out}")


def parse_settings(pairs: list[str]) -> dict:
    out = {}
    for p in pairs or []:
        k, _, v = p.partition("=")
        try:
            out[k] = json.loads(v)
        except json.JSONDecodeError:
            out[k] = v
    return out


def cmd_run(a) -> None:
    cfg = load_config(a.config)
    dev = AdbDevice(a.device, a.adb)
    dev.connect()
    game = Game(dev, cfg, TemplateLibrary(a.templates))
    settings = parse_settings(a.set)
    jobs = []
    for spec in a.job:
        name, _, rule = spec.partition(":")
        if name not in SCRIPTS:
            sys.exit(f"unknown script '{name}'. available: {', '.join(SCRIPTS)}")
        jobs.append(Job(SCRIPTS[name](game, settings), StopRule.parse(rule)))
    results = Runner(game, jobs, max_consecutive_errors=a.max_errors).run()
    for r in results:
        print(f"{r.name}: {r.reason} ({r.minutes} min) {r.stats}")


def main(argv=None) -> None:
    p = argparse.ArgumentParser(prog="emubot")
    p.add_argument("--config", default="config/default.json")
    p.add_argument("--templates", default="templates")
    p.add_argument("--adb", default="adb", help="path to adb")
    p.add_argument("-v", "--verbose", action="store_true")
    sub = p.add_subparsers(dest="cmd", required=True)

    s = sub.add_parser("check"); s.add_argument("--device", default="127.0.0.1:5555"); s.set_defaults(f=cmd_check)
    s = sub.add_parser("capture"); s.add_argument("--device", default="127.0.0.1:5555"); s.add_argument("--out"); s.set_defaults(f=cmd_capture)
    s = sub.add_parser("crop"); s.add_argument("--image", required=True); s.add_argument("--rect", required=True, help="x,y,w,h")
    s.add_argument("--name", required=True); s.set_defaults(f=cmd_crop)
    s = sub.add_parser("overlay"); s.add_argument("--image", required=True); s.add_argument("--out"); s.set_defaults(f=cmd_overlay)
    s = sub.add_parser("run"); s.add_argument("--device", default="127.0.0.1:5555")
    s.add_argument("--job", action="append", required=True,
                   help="script[:stop rule], e.g. cow_hides:hides_banked=500,minutes=120 (repeat to queue)")
    s.add_argument("--set", action="append", help="script setting key=value, e.g. min_hp=0.5")
    s.add_argument("--max-errors", type=int, default=5)
    s.set_defaults(f=cmd_run)

    a = p.parse_args(argv)
    Path("logs").mkdir(exist_ok=True)
    logging.basicConfig(
        level=logging.DEBUG if a.verbose else logging.INFO,
        format="%(asctime)s %(levelname)s %(name)s - %(message)s",
        handlers=[logging.StreamHandler(), logging.FileHandler("logs/emubot.log", encoding="utf-8")],
    )
    a.f(a)


if __name__ == "__main__":
    main()
