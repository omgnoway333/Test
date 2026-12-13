import pytest

from emubot.game import Timeout
from emubot.runner import Job, Runner
from emubot.script import Script, StopRule, StopScript
from emubot.scripts.cow_hides import CowHides
from fakes import CowWorld, make_game


def test_stop_rule_parse_and_reason():
    rule = StopRule.parse("hides_banked=10, minutes=30")
    assert rule.max_minutes == 30 and rule.stats == {"hides_banked": 10}
    from collections import Counter
    assert rule.reason(5, Counter(hides_banked=3)) is None
    assert rule.reason(5, Counter(hides_banked=10)) == "hides_banked reached 10"
    assert rule.reason(31, Counter()) == "ran for 30 min"


class Flaky(Script):
    name = "flaky"

    def __init__(self, game, fail_pattern):
        super().__init__(game)
        self.pattern = list(fail_pattern)
        self.recovered = 0

    def step(self):
        self.game.clock.sleep(1)
        if self.pattern and self.pattern.pop(0):
            raise Timeout("simulated")
        self.stats["done"] += 1

    def recover(self):
        self.recovered += 1


def test_runner_recovers_then_stops_on_rule():
    game = make_game(CowWorld())
    s = Flaky(game, [True, False, True, False])
    [res] = Runner(game, [Job(s, StopRule(stats={"done": 3}))], debug_dir=None).run()
    assert res.reason == "done reached 3"
    assert s.recovered == 2 and s.stats["errors"] == 2


def test_runner_gives_up_after_consecutive_errors_and_skips_rest():
    game = make_game(CowWorld())
    bad = Flaky(game, [True] * 10)
    later = Flaky(game, [])
    results = Runner(game, [Job(bad, StopRule()), Job(later, StopRule(stats={"done": 1}))],
                     max_consecutive_errors=3, debug_dir=None).run()
    assert len(results) == 1 and results[0].reason.startswith("error: 3 errors")


def test_runner_queue_moves_to_next_script_on_stopscript():
    class Quits(Script):
        name = "quits"
        def step(self):
            raise StopScript("all done")

    game = make_game(CowWorld())
    nxt = Flaky(game, [])
    results = Runner(game, [Job(Quits(game), StopRule()), Job(nxt, StopRule(stats={"done": 2}))],
                     debug_dir=None).run()
    assert [r.reason for r in results] == ["all done", "done reached 2"]


def test_cow_script_kills_and_loots():
    world = CowWorld()
    game = make_game(world)
    script = CowHides(game, {"bank": False})
    [res] = Runner(game, [Job(script, StopRule(stats={"hides_picked": 3}))], debug_dir=None).run()
    assert res.reason == "hides_picked reached 3", res
    assert world.inventory == 3
    assert script.stats["kills"] == 3
    assert script.stats.get("errors", 0) == 0


def test_cow_script_stops_when_full_without_banking():
    world = CowWorld()
    world.inventory = 27
    game = make_game(world)
    [res] = Runner(game, [Job(CowHides(game, {"bank": False}), StopRule(max_minutes=60))], debug_dir=None).run()
    assert res.reason == "inventory full"
    assert world.inventory == 28


def test_cow_script_stops_on_low_hp():
    world = CowWorld(hp=0.2)
    game = make_game(world)
    [res] = Runner(game, [Job(CowHides(game, {"bank": False}), StopRule(max_minutes=60))], debug_dir=None).run()
    assert res.reason.startswith("hitpoints low")
