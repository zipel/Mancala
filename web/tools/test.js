/* Checks the browser version without a browser. Run: node web/tools/test.js
   1. The rules and the opponent: the games and searches recorded by tools/rules.c, which the watch's own tests replay too.
   2. What happens on which press, in the situations that matter.
   3. Many random presses, clicks, taps and closed pages: no seed may get lost, and a kept game has to come back as it was. */
const assert = require('assert/strict'), path = require('path');
const { Board, Rival } = require('../src/rules.js'); Object.assign(globalThis, { Board, Rival });
const { Game } = require('../src/flow.js');
const { games, thoughts } = require(path.join(__dirname, '../../resources-test/games.json'));

// ---- 1. the rules ---------------------------------------------------------------------------------------------------------
let moves = 0;
for (const [starts, way, sum, low, high] of games) {
  const b = new Board(starts); let check = 1; const add = n => { check = (check * 31 + n) % 1000003; };
  for (const i of way) {
    const pit = b.turn * 7 + +i, side = b.turn, place = b.landing(pit), bounty = b.bounty(pit), prey = b.prey(pit); assert.ok(b.canSow(pit));
    b.lift(pit); while (b.hand) b.drop(); assert.deepEqual([b.at, b.caught(), prey], [place, bounty, bounty ? 12 - place : -1], 'what the rings promise'); assert.equal(b.turn, side);
    b.finish(); b.seeds.forEach(add); add(b.over ? 2 : b.turn); moves++;
  }
  assert.deepEqual([check, b.seeds[6], b.seeds[13], b.over], [sum, low, high, true]);
}
for (const [seeds, turn, ahead, worths] of thoughts) assert.deepEqual(Rival.worths(Board.unpack([seeds, turn]), ahead).map(x => x ?? 99999), worths);
console.log(`rules: ${games.length} recorded games, ${moves} moves, and ${thoughts.length} of the watch's thoughts, all as on the watch`);

let seed = 7; const any = n => (seed = seed * 48271 % 2147483647) % n, random = () => any(1e6) / 1e6;
{ // each level beats a careless player more often than the one below it, roughly
  const wins = Rival.LEVELS.map((_, level) => { let n = 0; for (let g = 0; g < 60; g++) { const b = new Board(g % 2); while (!b.over) { b.lift(Rival.choose(b, b.turn ? level : 3, random)); b.finish(); } if (b.lead() < 0) n++; } return n; });
  console.log('levels: wins of 60 games against level 4:', wins.join(', ')); assert.ok(wins[0] < 20 && wins[8] > 40);
}

// ---- 2. the situations that matter ------------------------------------------------------------------------------------------
let time = 0, stored = null;
const make = (more = {}) => new Game({ read: () => stored && JSON.parse(stored), write: x => { stored = JSON.stringify(x); }, clock: () => time, random, ...more });
const wait = (g, ms = 1) => { for (const until = time + ms; time < until; time += 16) g.frame(); for (let i = 0; g.busy() && i < 5000; i++) { time += 16; g.frame(); } };
const press = (g, ...buttons) => { for (const b of buttons) { time += 1000; g.press(b); wait(g); } };
const at = (g, seeds, turn = 0, two = false) => { g.games[two ? 1 : 0] = Board.unpack([seeds, turn]); time += 1000; g.enter(two); };

{ // the first game explains itself, and a press that comes too early doesn't close the page
  stored = null; const g = make(); time += 1000; g.press('start'); assert.deepEqual([g.mode, g.movement, g.page], ['play', 'tip', 0]); time += 100; g.press('start'); g.click(2); g.touch(2); assert.equal(g.movement, 'tip');
  time += 600; g.press('start'); assert.equal(g.movement, ''); assert.ok(g.board.untouched() && g.chosen === 2); assert.equal(g.seen, 1);
  time += 1000; g.press('start'); assert.equal(g.movement, 'sow'); wait(g); assert.deepEqual([g.movement, g.page, g.board.turn], ['tip', 1, 0]); // 4 seeds from the third pit: an extra turn
  time += 1000; g.press('start'); assert.equal(g.seen, 3); assert.equal(g.board.turn, 0); assert.equal(g.movement, ''); assert.deepEqual(make().board.pack(), g.board.pack());
}
{ // a click sows, a tap has to come twice, and both only hurry a move that is under way
  stored = null; const g = make(); g.seen = 15; g.begin(true); time += 1000; g.touch(0); assert.ok(g.tapped && !g.movement); g.touch(1); assert.equal(g.chosen, 1); g.touch(1); assert.equal(g.movement, 'sow');
  g.click(3); assert.equal(g.board.hand, 0); assert.equal(g.board.turn, 1); assert.ok(!g.hover(3) && g.hover(9)); g.click(9); assert.equal(g.movement, 'sow'); wait(g); assert.equal(g.board.turn, 1); assert.equal(g.board.seeds[13], 1);
  time += 1000; g.click(9); assert.equal(g.movement, '', 'an empty pit'); g.click(2); assert.equal(g.movement, '', "the other side's pit");
}
{ // the buttons go from left to right on both sides
  stored = null; const g = make(); g.seen = 15; g.begin(true); press(g, 'down'); assert.equal(g.chosen, 3); press(g, 'up', 'up'); assert.equal(g.chosen, 1); press(g, 'start'); assert.deepEqual([g.board.turn, g.chosen], [1, 9]); press(g, 'down'); assert.equal(g.chosen, 8); press(g, 'up', 'up'); assert.equal(g.chosen, 10);
}
{ // a win brings the next level, once
  stored = null; const g = make(); g.seen = 15; at(g, [0, 0, 0, 0, 0, 1, 25, 4, 4, 4, 0, 0, 0, 10]); press(g, 'start'); assert.deepEqual([g.mode, g.level, g.climbed, g.games[0]], ['over', 1, true, null]); assert.deepEqual([g.board.seeds[6], g.board.seeds[13]], [26, 22]);
  g.deaf = time + 600; g.press('start'); assert.equal(g.mode, 'over'); time += 700; g.press('start'); assert.equal(g.mode, 'play'); assert.ok(g.board.untouched()); assert.equal(make().level, 1);
  g.level = 8; at(g, [0, 0, 0, 0, 0, 1, 25, 4, 4, 4, 0, 0, 0, 10]); press(g, 'start'); assert.deepEqual([g.level, g.champion, g.row], [8, true, 1]);
  press(g, 'start'); press(g, 'start'); g.pause(); press(g, 'down', 'start'); assert.ok(g.asked); assert.equal(g.row, 1); press(g, 'start'); assert.equal(g.row, 0, 'given up'); assert.ok(g.board.untouched());
}
{ // a draw or a defeat stays on the level, and two players change nothing
  stored = null; const g = make(); g.seen = 15; g.level = 3; at(g, [0, 0, 0, 0, 0, 1, 23, 4, 4, 4, 0, 0, 0, 12]); press(g, 'start'); assert.deepEqual([g.mode, g.level, g.board.lead()], ['over', 3, 0]);
  at(g, [0, 0, 0, 0, 0, 1, 30, 4, 4, 4, 0, 0, 0, 5], 0, true); press(g, 'start'); assert.deepEqual([g.mode, g.two, g.level], ['over', true, 3]); press(g, 'back'); assert.deepEqual([g.mode, g.selected], ['menu', 1]);
}
{ // the catch and the end explain themselves, with the watch's words if it was the watch
  stored = null; const g = make(); g.seen = 3; at(g, [1, 0, 1, 0, 0, 0, 20, 3, 0, 0, 0, 5, 1, 17]); g.chosen = 0; press(g, 'start'); assert.deepEqual([g.movement, g.page, g.caught], ['tip', 2, 6]); press(g, 'start'); assert.ok(g.seen & 4);
}
const later = g => { const b = g.board.copy(); if (['sow', 'take', 'sweep'].includes(g.movement === 'tip' ? g.then : g.movement)) b.finish(); return b; }; // the board after the move that is under way
{ // closed in the middle of a move: the kept game is one move on, and the one on the screen isn't touched
  let mid = 0, ends = 0;
  for (let k = 0; k < 3000; k++) { stored = null; const g = make(); g.seen = any(16); g.level = any(9); g.deaf = 0; if (any(2)) g.begin(any(2) === 1); else at(g, [1, 0, 0, 0, 1, 0, 20 + any(9), 1, 0, 0, 0, 0, 1, 0].map((n, i, all) => i < 13 ? n : 48 - all.reduce((a, b) => a + b)), any(2), any(2) === 1);
    for (let i = any(30); i > 0; i--) { time += any(500); g.frame(); if (!any(4)) g.press(['start', 'down'][any(2)]); } if (g.mode !== 'play') continue;
    const b = later(g), state = JSON.stringify({ ...g }), level = g.level; g.leave(); assert.equal(JSON.stringify({ ...g }), state); if (g.board.hand) mid++;
    const h = make(); if (b.over) { ends++; assert.equal(h.mode, 'menu'); assert.equal(h.level, Math.min(8, level + (!g.two && b.lead() > 0 ? 1 : 0))); } else { assert.equal(h.mode, 'play'); assert.deepEqual(h.board.pack(), b.pack()); }
    wait(g); assert.equal(g.board.seeds.reduce((a, b) => a + b), 48); if (b.over && g.mode === 'over') assert.equal(g.level, h.level, 'counted once'); }
  assert.ok(mid > 300 && ends > 50);
}
{ // a level to try leaves the player's level and the waiting game alone
  stored = null; const g = make(); g.seen = 15; g.level = 2; g.begin(false); press(g, 'start', 'down', 'start'); time += 1000; g.press('start'); const mine = later(g).pack(); g.jump(8); assert.equal(g.strength(), 8); g.board.seeds = [0, 0, 0, 0, 0, 1, 25, 4, 4, 4, 0, 0, 0, 10]; time += 1000; g.click(5); wait(g);
  assert.deepEqual([g.mode, g.level, g.climbed, g.champion, g.row], ['over', 2, false, false, 0]); press(g, 'start'); assert.equal(g.practice, 8); press(g, 'back', 'down', 'down', 'start'); assert.deepEqual([g.mode, g.selected], ['menu', 0]); assert.deepEqual(g.games[0].pack(), mine);
}
{ // what can't be read is left aside
  const good = [[4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0], 0];
  for (const broken of ['5', '"x"', '[]', '{}', 'null', '{"games":7}', '{"games":[[1,2],{}],"last":0}', '{"last":"length","games":[null,null]}', '{"level":9,"row":-1,"seen":99,"starts":2}', '{"level":"a","games":[[[4,4],0],null],"last":0}', JSON.stringify({ games: [[good[0].map(n => n + 1), 0], [good[0], 2]], last: 1 }), JSON.stringify({ games: [[[0, 0, 0, 0, 0, 0, 30, 1, 1, 1, 1, 1, 1, 12], 0], null], last: 0 })]) {
    stored = broken; const g = make(); assert.equal(g.mode, 'menu', broken); assert.deepEqual([g.level, g.row, g.seen, g.starts], [0, 0, 0, 0]); press(g, 'start'); assert.equal(g.mode, 'play');
  }
  stored = JSON.stringify({ level: 4, games: [good, null], last: 0 }); const g = make(); assert.deepEqual([g.mode, g.level], ['play', 4]);
}
console.log('presses: all situations as on the watch');

// ---- 3. random presses --------------------------------------------------------------------------------------------------------
stored = null; let g = make(), overs = 0, closed = 0;
for (let i = 0; i < 300000; i++) {
  time += [0, 10, 40, 150, 400, 1500][any(6)]; const was = g.mode, x = any(100);
  if (x < 40) g.press(['up', 'down', 'start', 'start', 'start', 'back', 'menu'][any(any(4) ? 5 : 7)]);
  else if (x < 60 && g.mode === 'play') { const pit = any(15) - 1; if (any(2)) { g.hover(pit); if (any(2)) g.click(pit); } else g.touch(pit); }
  else if (x < 63 && ['menu', 'pause'].includes(g.mode)) g.choose(any(3));
  else if (x < 65 && any(40) === 0) g.jump(any(9));
  else if (x < 66) {
    g.leave();
    if (any(2)) { const old = g, b = g.mode === 'play' && g.practice < 0 && later(g); g = make(); closed++; if (!b || !b.over) for (const k of ['level', 'row', 'seen', 'starts']) assert.equal(g[k], old[k]); if (b) assert.deepEqual([g.mode, g.board?.pack()], b.over ? ['menu', undefined] : ['play', b.pack()]); }
  } else g.frame();
  if (g.mode === 'over' && was !== 'over') overs++;
  assert.ok(['menu', 'play', 'pause', 'over', 'help'].includes(g.mode) && g.selected >= 0 && g.selected < 3 && (g.mode !== 'help' || g.page >= 0));
  if (g.board) { assert.equal(g.board.seeds.reduce((a, b) => a + b) + g.board.hand, 48); if (g.mode === 'play' && g.mayChoose()) assert.ok(g.board.canSow(g.chosen)); }
}
console.log(`random: 300,000 presses, ${overs} games to their end, the page closed ${closed} times, no errors`);
