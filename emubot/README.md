# emubot

Screen-reading automation for an Android emulator, driven over ADB. It takes screenshots,
finds things with OpenCV (colour masks and template images), and sends taps. The first
script, `cow_hides`, kills cows in the Lumbridge cow field, picks up the hides and banks them.

Using this on the live Old School RuneScape servers breaks Jagex's rules and will get
the account banned. There are deliberately no anti-detection or "human-like" features.

## Layout

```
emubot/
  adb.py        screenshots, taps, swipes over ADB
  vision.py     regions, colour blobs, template matching
  game.py       what a script can see/do: inventory, cows, combat, hitpoints, waits
  route.py      fixed walking routes from JSON (minimap taps, stairs, bank booth...)
  script.py     Script base class and StopRule
  runner.py     runs a queue of scripts with stop rules, error recovery, logging
  scripts/      the scripts (cow_hides.py)
config/default.json   screen regions, colours, timings (1280x720)
routes/               walking routes (placeholders: record your own)
templates/            reference images you capture
tests/                runs the logic against a simulated cow field, no emulator needed
```

## Setup (on your PC)

```bash
python -m venv venv
venv\Scripts\activate            # Windows  (macOS/Linux: source venv/bin/activate)
pip install -r requirements-dev.txt
python -m pytest                 # should all pass
```

Emulator: 1280x720 landscape, 240 DPI, ADB on. In game: camera north, fixed zoom and pitch,
roofs hidden, NPC attack options on left-click.

```bash
python -m emubot check --device 127.0.0.1:5555
```

## Calibrate (one-off, about 30 minutes)

1. **Screenshots:** `python -m emubot capture` while standing in the cow field, with a hide on
   the ground, with a full inventory, with the bank open, and at the castle stairs.
2. **Regions:** open a screenshot in any image editor (Paint shows pixel coordinates) and fix
   the rects in `config/default.json`, then check them:
   `python -m emubot overlay --image screens/<file>.png`
   It draws every region, marks filled inventory slots, boxes detected cows, and prints
   what it sees. Adjust until it's right.
3. **Colours:** the cow `hsv` ranges are guesses. If cows aren't boxed (or grass/players are),
   tune them.
4. **Templates:** cut each reference image out of a screenshot:
   ```bash
   python -m emubot crop --image screens/x.png --rect 700,430,24,20 --name cowhide_ground
   ```
   Needed: `cowhide_ground`, `cowhide_inv`, `bank_booth`, `bank_open`, `deposit_inventory`,
   `bank_close`, `castle_stairs`, `menu_climb_up`, `menu_climb_down`.
5. **Routes:** edit `routes/*.json`. Each minimap step is where to tap on the minimap from the
   previous stopping point. Walk it by hand first and note the taps.

## Run

```bash
# until 500 hides are banked or 2 hours pass
python -m emubot run --job cow_hides:hides_banked=500,minutes=120

# test without banking: stops when the inventory is full
python -m emubot run --job cow_hides --set bank=false

# queue scripts: each runs until its rule, then the next starts
python -m emubot run --job cow_hides:hides_banked=100 --job cow_hides:minutes=30
```

Logs go to `logs/emubot.log`; a screenshot is saved to `debug/` on every error. After 5
errors in a row it stops instead of carrying on blind (`--max-errors`).

### cow_hides settings (`--set key=value`)

| key | default | meaning |
|---|---|---|
| `bank` | `true` | bank when full; `false` = stop when full |
| `min_hp` | `0.35` | stop if the hitpoints orb is below this |
| `loot_radius` | `200` | only pick up hides this many px from the player |
| `attack_timeout` | `8` | seconds for combat to start after tapping a cow |
| `fight_timeout` | `60` | longest one fight may take |
| `no_cow_timeout` | `60` | seconds with no cow on screen before it counts as an error |

## Writing another script

Subclass `Script`, keep progress in `self.state`, do one small piece of work per `step()`,
count things in `self.stats` (stop rules read them), and put the "get back to a known
state" logic in `recover()`. Register it in `emubot/scripts/__init__.py`.
