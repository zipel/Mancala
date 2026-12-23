# Mancala in the browser

The game on a drawn watch, at https://zipel.github.io/mancala/. `index.html` is the whole page in one file: it needs no server, loads
nothing from other sites and keeps the level and the games only in the browser.

    node web/tools/test.js            # rules, opponent, presses, random play
    node web/tools/build.js           # src/ and tools/picture.js -> index.html
    node web/tools/build.js preview   # also preview.png, for shared links (needs Google Chrome)

| File | What it does | On the watch |
| --- | --- | --- |
| `src/rules.js` | the rules and the nine opponents | `source/Board.mc`, `source/Rival.mc` |
| `src/flow.js` | screens, buttons, levels, movements | `source/Game.mc` |
| `src/view.js`, `src/heap.js` | draws them, clicks and taps; how seeds lie in a pit | `source/GameView.mc` |
| `src/watch.js` | the drawn watch: text, lists, buttons, keys (Dial 2048 has the same file) | `source/Sheet.mc` |

The test replays the recorded games and searches that the watch's own unit tests replay, so both play the same. A change to the rules or
to the opponents goes into `source/`, `tools/rules.c` and `src/rules.js`.

Different from the watch: with a mouse the pit under the pointer is chosen and one click sows; "Try any level" starts games that don't
count.

`src/letters.js` holds the shapes of the letters, made by `tools/make-letters.js` from Roboto (Google, Apache License 2.0). The title is
set in Pridi (Cadson Demak, SIL Open Font License 1.1).
