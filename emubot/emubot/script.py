"""Base class for scripts, and the stop rules that end them."""
from __future__ import annotations

import logging
from collections import Counter
from dataclasses import dataclass, field

from .game import Game


class StopScript(Exception):
    """Raise from a script to end it cleanly (e.g. low hitpoints, out of food)."""


@dataclass
class StopRule:
    """A script stops when any limit is reached. stats: {"hides_banked": 1000}."""

    max_minutes: float | None = None
    stats: dict[str, int] = field(default_factory=dict)

    def reason(self, minutes: float, counters: Counter) -> str | None:
        if self.max_minutes is not None and minutes >= self.max_minutes:
            return f"ran for {self.max_minutes:g} min"
        for key, target in self.stats.items():
            if counters[key] >= target:
                return f"{key} reached {target}"
        return None

    @classmethod
    def parse(cls, text: str | None) -> "StopRule":
        """'hides_banked=1000,minutes=90' -> StopRule."""
        rule = cls()
        for part in filter(None, (p.strip() for p in (text or "").split(","))):
            key, _, value = part.partition("=")
            if key == "minutes":
                rule.max_minutes = float(value)
            else:
                rule.stats[key] = int(value)
        return rule


class Script:
    """Subclass and implement step(). step() does one small piece of work and returns.

    Keep state in attributes (e.g. self.state) so the runner can call step() in a loop,
    check stop rules between steps, and call recover() after an error.
    """

    name = "script"
    default_settings: dict = {}

    def __init__(self, game: Game, settings: dict | None = None):
        self.game = game
        self.settings = {**self.default_settings, **(settings or {})}
        self.stats: Counter = Counter()
        self.status = "starting"
        self.log = logging.getLogger(f"script.{self.name}")

    def on_start(self) -> None: ...

    def step(self) -> None:
        raise NotImplementedError

    def recover(self) -> None:
        """Called after step() raised. Get back to a known state."""

    def on_stop(self) -> None: ...

    def set_status(self, text: str) -> None:
        if text != self.status:
            self.log.info(text)
        self.status = text
