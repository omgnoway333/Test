"""Fixed walking routes made of simple steps, loaded from JSON.

Step types:
  {"type": "minimap", "x": 1170, "y": 60}          tap the minimap, wait until the player stops
  {"type": "tap", "x": 640, "y": 300}               tap a screen point
  {"type": "tap_template", "name": "stairs", "timeout": 10, "region": "game_view"}
  {"type": "long_press_template", "name": "stairs"} open the action menu on something
  {"type": "wait", "seconds": 2}
  {"type": "wait_template", "name": "bank_open", "timeout": 10}
Every step may have "note": "..." for your own reference.
"""
from __future__ import annotations

import json
import logging
from pathlib import Path

from .game import Game

log = logging.getLogger(__name__)


class Route:
    def __init__(self, name: str, steps: list[dict]):
        self.name = name
        self.steps = steps

    @classmethod
    def load(cls, path: str | Path) -> "Route":
        path = Path(path)
        data = json.loads(path.read_text(encoding="utf-8"))
        return cls(data.get("name", path.stem), data["steps"])

    def reversed(self) -> "Route":
        """Same route walked backwards. Only minimap steps reverse cleanly; keep return routes
        as their own file when the route uses stairs or doors."""
        return Route(self.name + " (reversed)", list(reversed(self.steps)))

    def walk(self, game: Game) -> None:
        for i, step in enumerate(self.steps, 1):
            log.debug("%s step %d/%d: %s", self.name, i, len(self.steps), step)
            run_step(game, step)


def run_step(game: Game, step: dict) -> None:
    kind = step["type"]
    timeout = float(step.get("timeout", 10))
    region = step.get("region")
    if kind == "minimap":
        game.tap(step["x"], step["y"])
        game.wait_until_still(timeout=float(step.get("timeout", 25)))
    elif kind == "tap":
        game.tap(step["x"], step["y"])
    elif kind == "tap_template":
        m = game.wait_until(lambda: game.find(step["name"], region), timeout, step["name"])
        game.tap(*m.center)
        if step.get("wait_still"):
            game.wait_until_still(timeout=25)
    elif kind == "long_press_template":
        m = game.wait_until(lambda: game.find(step["name"], region), timeout, step["name"])
        game.long_press(*m.center)
    elif kind == "wait":
        game.clock.sleep(float(step["seconds"]))
    elif kind == "wait_template":
        game.wait_until(lambda: game.find(step["name"], region), timeout, step["name"])
    else:
        raise ValueError(f"unknown route step type: {kind}")
