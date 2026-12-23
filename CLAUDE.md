# Mancala

Kalah with six pits and four seeds for Garmin watches, against the watch (nine levels) or for two on one watch. Free. Shared rules
for all apps are in `../CLAUDE.md`.

**This repo is public.** Keep personal details, business plans and notes about other developers out of every file and commit
message.

## Status (2026-12-23)

First version. All 118 products build without warnings, and the 77 unit tests pass in the simulator on the fēnix 8 47 mm and the
Forerunner 55. Looked at in the simulator on those two, the fēnix 7 and the Venu 3. **Nothing has been tried on a real watch.** To
find out there:

- Does the watch think fast enough on levels 8 and 9? It looks at 100 positions at most every 50 ms, and stops after 30 ms.
- Does holding Up arrive as `KEY_MENU`, and a sideways swipe as Back?
- Is a pit large enough for a finger? Two taps are needed, so a wrong one does no harm.

Not done yet: a store listing, vibration, more languages, Instinct and rectangular watches.

## How it plays

- The player is gold: the lower pits from left to right, the store at 3 o'clock. The player always starts; two players take turns
  to start.
- The nine opponents look 1 to 5 moves ahead; the lower ones also play anything now and then (`Rival.LEVELS`, the same table as in
  `tools/rules.c`). Each beats the one below in 60 to 74% of the games. Looking 6 ahead gained nothing.
- A rule is explained the first time it matters, right after it happened, and in "How to play". It counts as read once a press has
  closed it.
- While choosing, the rings and the middle say what the pit would bring ("Extra turn", "Catches 5"). A tap only chooses, also the pit
  that is chosen from the start; a second tap sows.
- "Start again" asks first. Giving up ends the wins in a row on level 9, as a loss or a draw does.

## Code

- `source/Board.mc` has the rules twice: `sow()` plays a whole move for the opponent's search, the other functions play it seed by
  seed for the screen. The tests compare both with games recorded by `tools/rules.c`. After changing a rule, change all three and
  `web/src/rules.js`, and record again (first lines of `rules.c`).
- `Rival.mc`: the search, cut into slices, as the watchdog stops an app that computes for too long. The deepest level looks at up
  to about 1,500 positions per move.
- `Game.mc`: flow, buttons, storage (`kept`, `alone`, `two`). A press during a movement only ends the movement,
  and one that comes just too late for it is ignored (`patience`). `GameView.mc`:
  drawing and taps. `Sheet.mc`: what every screen needs; Dial 2048 has the same file. `Look.mc`: three sets of colours. `Demo.mc`:
  only in `./build.sh demo`.
- Made by tools, don't edit by hand: `*.jungle` and `resources-icon/` (`tools/make-watch-files.js`), `resources-digits/`
  (`tools/make-digits.js`), `resources-test/games.json` (`tools/rules.c`).
- `web/` is the browser version, online at https://zipel.github.io/mancala/ (see `web/README.md`). After a change to the rules, the
  opponents or the screens: `node web/tools/test.js && node web/tools/build.js preview`, then copy `web/index.html` and
  `web/preview.png` to `mancala/` in the zipel.github.io repository. `web/src/watch.js` and `web/tools/build.js` are the same files in
  Dial 2048.
- Never change the app id in `manifest.xml`.
