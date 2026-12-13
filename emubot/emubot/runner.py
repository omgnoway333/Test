"""Runs a queue of scripts, each until its stop rule, with error recovery and logging."""
from __future__ import annotations

import logging
from dataclasses import dataclass
from pathlib import Path

import cv2

from .game import Game
from .script import Script, StopRule, StopScript

log = logging.getLogger(__name__)


@dataclass
class Job:
    script: Script
    rule: StopRule


@dataclass
class JobResult:
    name: str
    reason: str
    minutes: float
    stats: dict


class Runner:
    def __init__(
        self,
        game: Game,
        jobs: list[Job],
        max_consecutive_errors: int = 5,
        debug_dir: str | Path | None = "debug",
        report_every_min: float = 10.0,
    ):
        self.game = game
        self.jobs = jobs
        self.max_errors = max_consecutive_errors
        self.debug_dir = Path(debug_dir) if debug_dir else None
        self.report_every = report_every_min * 60
        self.results: list[JobResult] = []

    def run(self) -> list[JobResult]:
        for job in self.jobs:
            result = self._run_job(job)
            self.results.append(result)
            log.info("%s stopped: %s after %.1f min, %s", result.name, result.reason, result.minutes, result.stats)
            if result.reason.startswith("error:") or result.reason == "interrupted":
                log.warning("not starting the remaining scripts")
                break
        return self.results

    def _run_job(self, job: Job) -> JobResult:
        s, clock = job.script, self.game.clock
        start = clock.now()
        next_report = start + self.report_every
        errors = 0
        minutes = lambda: (clock.now() - start) / 60  # noqa: E731
        log.info("starting %s (stop rule: %s)", s.name, job.rule)

        def finish(reason: str) -> JobResult:
            try:
                s.on_stop()
            except Exception:  # noqa: BLE001
                log.exception("%s on_stop failed", s.name)
            return JobResult(s.name, reason, round(minutes(), 2), dict(s.stats))

        try:
            s.on_start()
            while True:
                reason = job.rule.reason(minutes(), s.stats)
                if reason:
                    return finish(reason)
                try:
                    s.step()
                    errors = 0
                except StopScript as e:
                    return finish(str(e) or "script finished")
                except Exception as e:  # noqa: BLE001 - any failure: record, recover, retry
                    errors += 1
                    s.stats["errors"] += 1
                    log.warning("%s error %d/%d: %s", s.name, errors, self.max_errors, e)
                    self._save_debug(s.name, s.stats["errors"])
                    if errors >= self.max_errors:
                        return finish(f"error: {errors} errors in a row, last: {e}")
                    try:
                        s.recover()
                    except Exception as e2:  # noqa: BLE001
                        log.warning("%s recover failed: %s", s.name, e2)
                if clock.now() >= next_report:
                    log.info("%s: %s, %.0f min, %s", s.name, s.status, minutes(), dict(s.stats))
                    next_report += self.report_every
        except KeyboardInterrupt:
            return finish("interrupted")
        except Exception as e:  # noqa: BLE001 - on_start failed (e.g. missing route file)
            log.exception("%s could not run", s.name)
            return finish(f"error: {e}")

    def _save_debug(self, name: str, n: int) -> None:
        if not self.debug_dir or self.game.img is None:
            return
        self.debug_dir.mkdir(parents=True, exist_ok=True)
        path = self.debug_dir / f"{name}_error{n:03d}.png"
        cv2.imwrite(str(path), self.game.img)
        log.info("saved screenshot %s", path)
