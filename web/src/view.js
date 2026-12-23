/* Draws the game, like source/GameView.mc on the watch, and starts it. The places lie in a ring round the dial: the lower side's pits from
   left to right along the bottom, its store at 3 o'clock, the upper side's pits from right to left along the top, its store at 9 o'clock. */
{
  const { c, M, SMALL, LARGE, $, disc, slab, write, line, rows, rowAt, startHint } = Watch;
  const INK = '#fff', SOFT = '#a9b2c3', DIM = '#4a5163', GOLD = '#ffcf33', RED = '#ff4b4b', GREEN = '#7ed957', BUTTON = '#2c6fc4';
  const SIDES = [GOLD, '#4fc3f7'], RIMS = ['#7a6220', '#23607f'], BOWLS = ['#2a230f', '#0f2430'];   // the stores, the rims of the pits, the pits
  const SEEDS = ['#ff6b6b', '#ffd166', '#4ecdc4', '#c38bff', '#8fe36b', '#ff9f5a', '#7fb2ff'];
  const [S, L, XL] = [34, LARGE, 58];                        // digits beside a pit, a catch, a store
  const RING = 178, STORES = 150, COUNTS = 124, PIT = 36, WIDE = 129;        // how far pits, stores and numbers are from the middle; the size of a pit and a store

  const KEY = 'mancala';
  const read = () => { try { return JSON.parse(localStorage.getItem(KEY)); } catch { return null; } };
  const keep = x => { try { localStorage.setItem(KEY, JSON.stringify(x)); } catch { /* no storage: play without it */ } };
  const game = new Game({ read, write: keep });

  // ---- places and seeds -----------------------------------------------------------------------------------------------------

  // The point at this place of the ring, also between two places, so far from the middle.
  function around(place, far) {
    const a = (place - 6) * 2 * Math.PI / Board.PLACES;
    return [M + far * Math.cos(a), M - far * Math.sin(a)];
  }
  const radius = place => place % 7 === 6 ? STORES : RING;

  const digits = (s, x, y, size, color) => write(s, x, y, size, color, LETTERS.digits);

  // Seeds that lie here. Which colours they have depends on the place, so a pit keeps its look.
  function drawSeeds(x, y, n, place) {
    const r = n < 9 ? 9 : 8;                                 // many seeds are a little smaller
    heap(n).forEach(([dx, dy], i) => {
      disc(x + dx, y + dy, r, SEEDS[(place * 3 + i) % SEEDS.length]);
      disc(x + dx - 3, y + dy - 3, 2, INK);                  // glass
    });
  }

  // ---- the board ------------------------------------------------------------------------------------------------------------

  function drawBoard() {
    const b = game.board, moving = game.movement, free = game.mayChoose(), still = Watch.still;
    const t = !moving || still ? 0 : game.progress();        // for people who want little movement, seeds hop from place to place
    const target = free ? b.landing(game.chosen) : -1, prey = free ? b.prey(game.chosen) : -1;
    const leaves = i => moving === 'sweep' || (moving === 'take' && (i === b.at || i === 12 - b.at));
    for (let i = 0; i < Board.PLACES; i++) {
      if (i % 7 === 6) drawStore(i, b.seeds[i], i === target || (moving === 'again' && i === b.at));
      else drawPit(i, leaves(i) ? 0 : b.seeds[i], free && i === game.chosen ? 5 : i === target || (moving === 'take' && leaves(i)) ? 2 : 0, i === prey);
    }
    if (moving === 'sow') {
      const next = b.after(b.at), step = (next - b.at + Board.PLACES) % Board.PLACES;
      const [x, y] = around(b.at + t * step, radius(b.at) * (1 - t) + radius(next) * t);
      disc(x, y, PIT - 2, INK);
      disc(x, y, PIT - 5, '#000');
      drawSeeds(x, y, b.hand, game.played);
    } else if (moving === 'take' || moving === 'sweep') {
      const k = moving === 'sweep' ? t : Math.max(0, (t - 0.4) / 0.6);
      for (let i = 0; i < Board.PLACES; i++) {
        if (i % 7 === 6 || !b.seeds[i] || !leaves(i)) continue;
        const from = around(i, RING), to = around(moving === 'sweep' ? Board.owner(i) * 7 + 6 : b.store(), STORES);
        drawSeeds(from[0] + (to[0] - from[0]) * k, from[1] + (to[1] - from[1]) * k, b.seeds[i], i);
      }
    }
    drawMiddle(b, moving);
  }

  // mark: the width of the white ring round it, 5 if it is chosen, 2 if the last seed falls here. The ring is red if that would catch these seeds.
  function drawPit(place, n, mark, prey) {
    const side = Board.owner(place), [x, y] = around(place, RING), marked = mark > 0 || prey;
    const last = place === game.played && game.mayChoose() && side !== game.board.turn; // the other side's last move
    if (marked) disc(x, y, PIT - 2 + (prey ? 3 : mark), prey ? RED : INK);
    disc(x, y, PIT - 2, marked ? '#000' : last ? SIDES[side] : RIMS[side]);
    disc(x, y, PIT - (last && !prey ? 7 : 5), BOWLS[side]);
    if (!n) return;
    drawSeeds(x, y, n, place);
    digits(n, ...around(place, COUNTS), S, mark === 5 ? INK : SIDES[side]);
  }

  function drawStore(place, n, marked) {
    const side = Board.owner(place), left = side ? 13 : 312, h = 2 * PIT;
    if (marked) {
      slab(left - 5, M - h / 2 - 5, WIDE + 10, h + 10, h / 2 + 5, INK);
      slab(left - 2, M - h / 2 - 2, WIDE + 4, h + 4, h / 2 + 2, '#000');
    }
    slab(left, M - h / 2, WIDE, h, h / 2, SIDES[side]);
    digits(n, left + WIDE / 2, M, XL, '#000');
  }

  // Whose turn it is, or what is happening.
  function drawMiddle(b, moving) {
    const color = SIDES[b.turn];
    if (moving === 'sow') digits(b.hand, M, M, XL, color);
    else if (moving === 'take') write(`+${game.caught}`, M, M, L, color);
    else if (moving === 'sweep' || moving === 'end') block('The', 'end', INK);
    else if (moving === 'again') block('Extra', 'turn!', color);
    else block(...outlook(b, moving), color);
    if (!moving && game.tapped) write('Tap again', M, M + 66, SMALL, INK);
  }

  // What the pit that the player just chose would bring, if that is more than usual, or whose turn it is.
  function outlook(b, moving) {
    if (game.moved && !moving) {
      const n = b.bounty(game.chosen);
      if (n) return ['Catches', n];
      if (b.landing(game.chosen) === b.store()) return ['Extra', 'turn'];
    }
    if (game.two) return [b.turn ? 'Blue' : 'Gold', 'plays'];
    return b.turn ? ['Watch', 'plays'] : ['Your', 'turn'];
  }

  function block(above, below, color) {
    write(above, M, M - 16, SMALL, color);
    write(below, M, M + 16, SMALL, color);
  }

  // ---- the other screens ----------------------------------------------------------------------------------------------------

  const levelName = () => `Level ${game.strength() + 1} of 9`;

  function drawMenu() {
    disc(M, 64, 40, '#b9824a');
    disc(M, 64, 33, '#4a2f17');
    for (let i = 0; i < 4; i++) disc(M + (i % 2 ? 13 : -13), i < 2 ? 51 : 77, 11, SEEDS[i]);
    line('Mancala', 140, LARGE, INK);
    rows(Game.MENU, game.selected, 208);
    if (game.selected > 1) return;
    const two = game.selected === 1, b = game.games[game.selected], [low, high] = two ? ['Gold', 'blue'] : ['You', 'watch'];
    line(b && !b.untouched() ? `${low} ${b.seeds[6]}, ${high} ${b.seeds[13]}` : two ? 'On one screen' : `Level ${game.level + 1} of 9`, 386, SMALL, GOLD);
  }

  function drawPause() {
    line(game.two ? 'Two players' : levelName(), 100, SMALL, GOLD);
    rows(game.asked ? Game.ASK : Game.PAUSE, game.selected, 184);
  }

  // The rules. Those about an extra turn and a catch are about the watch if that is what just happened.
  const RULES = {
    1: [['Extra turn', 'If your last seed falls', 'into your own store,', 'you get an extra turn.'], ['Extra turn', "The watch's last seed", 'fell into its own store:', 'it gets an extra turn.']],
    2: [['A catch', 'If your last seed falls', 'into an empty pit of yours,', 'you also get the seeds', 'in the pit across.'], ['A catch', "The watch's last seed", 'fell into its own empty pit:', 'it also gets the seeds', 'in the pit across.']],
    3: [['The end', 'When one side is empty,', 'the game is over.', 'Seeds that are left go', 'to the store of their side.']],
  };
  const rule = () => {
    const byWatch = game.mode === 'play' && !game.two && game.board.turn === 1 ? 1 : 0;
    return RULES[game.page][byWatch] || RULES[game.page][0];
  };

  function drawPage() {
    if (game.page === 0) {
      ['Choose a gold pit.', 'Its seeds go round,', 'one into each place.'].forEach((s, i) => line(s, 78 + 44 * i, SMALL, INK));
      ['Most seeds in the', 'gold store: you win.'].forEach((s, i) => line(s, 220 + 44 * i, SMALL, GOLD));
      (Watch.finger ? ['Tap a pit: choose', 'Tap again: sow'] : ['Click a pit', 'to sow its seeds']).forEach((s, i) => line(s, 318 + 44 * i, SMALL, SOFT));
    } else {
      rule().forEach((s, i) => line(s, i ? 76 + 44 * i : 66, SMALL, i ? INK : GOLD));
      drawExample(game.page);
    }
    if (game.mode === 'help') for (let i = 0; i < Game.TIPS; i++) disc(M + 24 * i - 12 * (Game.TIPS - 1), 416, i === game.page ? 7 : 4, i === game.page ? GOLD : SOFT);
    startHint();
  }

  // The rule as a small picture under its text, with the rings that show it on the board.
  function drawExample(page) {
    if (page === 1) {                                        // one seed each into two pits and into the store
      drawBowl(124, 318, 0, 1);
      drawBowl(192, 318, 0, 1);
      slab(238, 285, 108, 66, 33, INK);
      slab(241, 288, 102, 60, 30, '#000');
      drawLittleStore(292, 318, 0, '+1');
    } else if (page === 2) {                                 // the last seed and those across go to the store
      drawBowl(150, 305, 1, 3, RED);
      drawBowl(150, 371, 0, 1, INK);
      c.fillStyle = INK;
      c.beginPath();
      c.moveTo(224, 338);
      c.lineTo(206, 326);
      c.lineTo(206, 350);
      c.fill();
      c.fillRect(188, 335, 20, 7);
      drawLittleStore(292, 338, 0, '+4');
    } else {                                                 // each side has its store
      drawLittleStore(172, 338, 1, '+3');
      drawLittleStore(282, 338, 0, '+5');
    }
  }

  function drawBowl(x, y, side, n, ring) {
    if (ring) disc(x, y, 32, ring);
    disc(x, y, 28, ring ? '#000' : RIMS[side]);
    disc(x, y, 25, BOWLS[side]);
    drawSeeds(x, y, n, side + 1);
  }

  function drawLittleStore(x, y, side, label) {
    slab(x - 48, y - 27, 96, 54, 27, SIDES[side]);
    write(label, x, y, SMALL, '#000');
  }

  function drawOver() {
    const b = game.board, lead = b.lead(), won = lead > 0, tried = game.practice >= 0;
    line(!lead ? 'A draw' : game.two ? (won ? 'Gold wins!' : 'Blue wins!') : won ? 'You win!' : 'The watch wins', 68, LARGE, lead ? SIDES[won ? 0 : 1] : INK);
    for (const side of [0, 1]) {
      const x = M + (side ? 62 : -62);
      digits(b.seeds[side * 7 + 6], x, 136, XL, SIDES[side]);
      write((game.two ? ['Gold', 'Blue'] : ['You', 'Watch'])[side], x, 180, SMALL, SOFT);
    }
    if (!game.two) {
      const note = tried ? 'A try-out, not counted' : game.climbed ? `Level ${game.level} beaten` : !game.champion ? levelName() : game.row > 1 ? `Wins in a row: ${game.row}` : 'All nine levels beaten';
      line(note, 232, SMALL, game.climbed || game.champion ? GREEN : SOFT);
      const done = game.champion ? 9 : game.level;
      for (let i = 0; i < 9; i++) {
        disc(M + 26 * (i - 4), 276, 8, i < done ? GREEN : DIM);
        if (i >= done) disc(M + 26 * (i - 4), 276, 6, '#000');
      }
    }
    slab(107, 314, 240, 62, 31, BUTTON);
    write(game.climbed ? `Level ${game.level + 1}` : 'Play again', M, 345, SMALL, INK);
    startHint();
  }

  // ---- mouse and taps -------------------------------------------------------------------------------------------------------

  // The place at this point, or -1 in the middle.
  function placeAt(x, y) {
    if (Math.hypot(x - M, y - M) < 90) return -1;
    return (Math.round(Math.atan2(M - y, x - M) / (2 * Math.PI) * Board.PLACES) + 6 + Board.PLACES) % Board.PLACES;
  }

  function click(x, y, mouse) {
    if (game.mode === 'menu' || game.mode === 'pause') {
      const item = rowAt(y);
      if (item >= 0) game.choose(item);
    } else if (game.mode === 'over') {
      if (y > 296) game.press('start');
    } else if (game.mode === 'help' || game.movement === 'tip') {
      game.press('start');
    } else if (mouse) {
      game.click(placeAt(x, y));
    } else {
      game.touch(placeAt(x, y));
    }
  }

  // The mouse chooses a pit and moves through lists, before it clicks. True if a click would do something here.
  function follow({ x, y }) {
    if (game.mode === 'menu' || game.mode === 'pause') {
      const item = rowAt(y, { top: game.mode === 'menu' ? 208 : 184, size: 3 });
      if (item >= 0) game.point(item);
      return item >= 0;
    }
    if (game.mode === 'over') return y > 296;
    return game.mode === 'help' || game.movement === 'tip' || game.hover(placeAt(x, y));
  }

  // ---- for screen readers ---------------------------------------------------------------------------------------------------

  const pitName = place => `Pit ${place > 6 ? 13 - place : place + 1}`;     // from the left
  const seeds = n => `${n} seed${n === 1 ? '' : 's'}`;
  function tell() {
    const b = game.board;
    if (game.mode === 'menu') return `Mancala. ${Game.MENU[game.selected]}`;
    if (game.mode === 'pause') return `Pause. ${(game.asked ? Game.ASK : Game.PAUSE)[game.selected]}`;
    if (game.mode === 'over') return `The end. ${game.two ? 'Gold' : 'You'} ${b.seeds[6]}, ${game.two ? 'blue' : 'watch'} ${b.seeds[13]}. Press Start to play again.`;
    if (game.mode === 'help' || game.movement === 'tip') return game.page ? rule().join(' ') : 'Choose a gold pit. Its seeds go round, one into each place. Most seeds in the gold store: you win.';
    if (game.movement) return '';
    const n = b.bounty(game.chosen), brings = n ? `, catches ${n}` : b.landing(game.chosen) === b.store() ? ', extra turn' : '';
    const last = game.played >= 0 && Board.owner(game.played) !== b.turn ? ` ${game.two ? 'The other side' : 'The watch'} sowed ${pitName(game.played).toLowerCase()}.` : '';
    return `${game.two ? (b.turn ? 'Blue plays.' : 'Gold plays.') : 'Your turn.'}${last} ${pitName(game.chosen)}: ${seeds(b.seeds[game.chosen])}${brings}. Stores: ${b.seeds[6]} and ${b.seeds[13]}.`;
  }

  // ---- start ----------------------------------------------------------------------------------------------------------------

  function paint() {
    game.frame();
    const hot = Watch.mouse ? follow(Watch.mouse) : false;
    if (game.mode === 'menu') drawMenu();
    else if (game.mode === 'pause') drawPause();
    else if (game.mode === 'over') drawOver();
    else if (game.mode === 'help' || game.movement === 'tip') drawPage();
    else drawBoard();
    const text = tell();
    if (text) Watch.say(text);
    return hot;
  }

  // A level to try, from the buttons on the page.
  $('tools').addEventListener('click', e => {
    const level = e.target.closest('button')?.dataset.level;
    if (!level) return;
    game.jump(+level);
    Watch.show();
    Watch.focus();
  });

  Watch.start({ paint, busy: () => game.busy(), press: b => game.press(b), click, leave: () => game.leave() });
  window.mancala = { game, Watch };                          // for tests in the browser's console
}
