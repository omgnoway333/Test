"""Kill cows in the Lumbridge cow field, pick up the hides, bank them, repeat.

Start it standing in the cow field with an empty-ish inventory, camera facing north.
"""
from __future__ import annotations

from ..game import Timeout
from ..route import Route
from ..script import Script, StopScript
from ..vision import Rect, nearest

FIND_COW, FIGHTING, LOOT, BANK = "find_cow", "fighting", "loot", "bank"


class CowHides(Script):
    name = "cow_hides"
    default_settings = {
        "route_to_bank": "routes/lumbridge_cows_to_bank.json",
        "route_to_cows": "routes/bank_to_lumbridge_cows.json",
        "min_hp": 0.35,           # stop if the hitpoints orb is below this
        "attack_timeout": 8.0,    # seconds for combat to start after tapping a cow
        "fight_timeout": 60.0,    # longest a single fight may take
        "kill_grace": 1.5,        # health bar must stay gone this long to count as a kill
        "loot_timeout": 4.0,      # how long to look for the hide after a kill
        "loot_radius": 200,       # only pick up hides this close (px) to the player
        "no_cow_timeout": 60.0,   # give up (recover) after this long with no cows on screen
        "bank_inventory_region": "inventory",
        "bank": True,             # False = stop when the inventory is full instead of banking
    }

    def on_start(self) -> None:
        self.state = FIND_COW
        self.target: Rect | None = None
        if self.settings["bank"]:
            self.to_bank = Route.load(self.settings["route_to_bank"])
            self.to_cows = Route.load(self.settings["route_to_cows"])

    # -------------------------------------------------------------------
    def step(self) -> None:
        g = self.game
        g.refresh()
        if g.hp_fraction() < self.settings["min_hp"]:
            raise StopScript(f"hitpoints low ({g.hp_fraction():.0%})")
        {FIND_COW: self.find_cow, FIGHTING: self.fight, LOOT: self.loot, BANK: self.bank}[self.state]()

    def find_cow(self) -> None:
        g = self.game
        if g.inventory_full():
            self.state = BANK
            return
        if g.hp_bar_visible():  # something is already fighting us
            self.state = FIGHTING
            return
        self.set_status("looking for a cow")
        cows = g.wait_until(g.find_cows, self.settings["no_cow_timeout"], "a cow on screen")
        target = nearest(cows, g.r["player"].center)
        g.tap_rect(target)
        try:
            g.wait_until(g.hp_bar_visible, self.settings["attack_timeout"], "combat to start")
        except Timeout:
            self.stats["missed_attacks"] += 1  # cow was busy, walked off, or wasn't a cow
            return
        self.target = target
        self.state = FIGHTING

    def fight(self) -> None:
        g = self.game
        self.set_status("fighting")
        g.wait_until(lambda: not g.hp_bar_visible(), self.settings["fight_timeout"], "the fight to end")
        g.clock.sleep(self.settings["kill_grace"])
        g.refresh()
        if g.hp_bar_visible():
            return  # bar came back (between hits); keep fighting
        self.stats["kills"] += 1
        self.state = LOOT

    def loot(self) -> None:
        g = self.game
        self.set_status("looking for the hide")
        player = g.r["player"].center
        radius2 = self.settings["loot_radius"] ** 2

        def hide_nearby():
            hides = [
                m.rect for m in g.find_all("cowhide_ground", "game_view")
                if (m.center[0] - player[0]) ** 2 + (m.center[1] - player[1]) ** 2 <= radius2
            ]
            return nearest(hides, player)

        try:
            hide = g.wait_until(hide_nearby, self.settings["loot_timeout"], "a hide on the ground")
        except Timeout:
            self.state = FIND_COW
            return
        before = g.inventory_count()
        g.tap_rect(hide)
        try:
            g.wait_until(lambda: g.inventory_count() > before, 8.0, "the hide to reach the inventory")
            self.stats["hides_picked"] += 1
        except Timeout:
            self.stats["missed_loot"] += 1
        self.state = BANK if g.inventory_full() else FIND_COW

    def bank(self) -> None:
        g = self.game
        if not self.settings["bank"]:
            raise StopScript("inventory full")
        self.set_status("walking to the bank")
        self.to_bank.walk(g)  # route ends with the bank screen open
        g.wait_until(lambda: g.find("bank_open"), 10, "the bank to open")
        hides = len(g.find_all("cowhide_inv", self.settings["bank_inventory_region"]))
        self.set_status(f"depositing {hides} hides")
        g.tap_rect(g.wait_until(lambda: g.find("deposit_inventory"), 5, "deposit button").rect)
        g.wait_until(lambda: not g.find_all("cowhide_inv", self.settings["bank_inventory_region"]),
                     8, "the inventory to empty")
        self.stats["hides_banked"] += hides
        self.close_bank()
        self.set_status("walking back to the cows")
        self.to_cows.walk(g)
        self.state = FIND_COW

    # -------------------------------------------------------------------
    def close_bank(self) -> None:
        g = self.game
        g.refresh()
        if g.find("bank_open"):
            close = g.find("bank_close")
            if close:
                g.tap_rect(close.rect)

    def recover(self) -> None:
        g = self.game
        self.close_bank()
        g.refresh()
        if self.settings["bank"] and g.inventory_full():
            self.state = BANK
        else:
            self.state = FIND_COW
