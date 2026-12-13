# Grand Prix Pop: browser checks

Headless Playwright scripts that load the game and check it. Each one prints what it saw and ends with a list of page errors (`[]` means none). Screenshots go to `tests/out/`, which is git-ignored.

Setup: `npm i playwright` and then `npx playwright install chromium`, unless Chromium is already installed. Run the scripts from any folder:

| Script | What it checks |
|---|---|
| `node tests/layout.js` | 11 screen sizes from phone to desktop: no scrolling, stage and panel fit, Go button not clipped |
| `node tests/circuits.js` | All 4 circuits: place every car, run rounds, open the menu |
| `node tests/quickwins.js` | Toasts on disabled buttons, pause (button and `P` key), old-save upgrade refund |
| `node tests/features.js` | Difficulty picker, first-round nudge, keyboard placing and upgrades, end-of-race stats |
| `node tests/audio.js` | Audio unlock on first tap, the three music tracks, the loud/quiet/off button |
| `node tests/rotate.js` | Turns a phone between upright and sideways (including short in-app heights): taps place cars in the right spot and the upgrade buttons stay on screen |
| `node tests/kerbs.js` | Builds each circuit and saves kerb screenshots (`K_*.png`) to look over |
| `node tests/coop.js` | Two tabs in co-op over a mocked room: join, place, upgrade, host leaving |
| `node tests/bot.js airfield 1 spin 40` | Balance bot: plays a whole race (circuit, difficulty 0–2, strategy `bal`/`frogs`/`spin`/`eco`, last round) and prints lives lost per round |

The checks that need game internals load a temporary copy of `index.html` with a `window.__T` hook added (see `util.js`). The co-op check starts its own local web server on a free port.

Saved games in the scripts use `v:2`. An older version number makes the game refund upgrades, as it does for real players with old saves.
