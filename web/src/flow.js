/* What happens on which press, like source/Game.mc on the watch. view.js draws it, watch.js passes on buttons, keys, clicks and taps.
   It needs no page, so tools/test.js can play it too. */
class Game {
  static MENU = ['Play', 'Two players', 'How to play'];
  static PAUSE = ['Go on', 'Start again', 'Main menu'];
  static ASK = ['Go on', 'End this game?', 'Main menu'];
  static TIPS = 4;              // the pages of rules: the basics, once more, a catch, the end

  // read() gives back what write(x) kept. The rest is for the tests.
  constructor({ read = () => null, write = () => {}, clock = () => performance.now(), random = Math.random } = {}) {
    Object.assign(this, { read, write, clock, random });
    this.mode = 'menu';         // menu, play, pause, over, help
    this.selected = 0;
    this.board = null;
    this.two = false;           // two players on one screen
    this.practice = -1;         // a level to try from the page, which doesn't count
    this.chosen = 0;            // the pit that Start sows
    this.moved = false;         // the player chose it, not the game
    this.tapped = false;        // with a tap, so that a second tap sows it
    this.played = -1;           // the pit that was sown last
    this.page = 0;              // of the rules
    this.asked = false;         // "Start again" was pressed once: it ends the game, so it takes a second press
    this.patience = 600;        // for so many ms a new page or the end of a game ignores presses that were meant for the board
    // Kept between visits.
    this.level = 0;             // 0 to 8
    this.row = 0;               // wins in a row on the last level
    this.seen = 0;              // a bit for each page of rules that a press has closed
    this.starts = 0;            // two players take turns to start
    this.games = [null, null];  // the game against the watch and the one for two wait here
    this.picks = [2, 9];        // the pit that each side chose last; 2 and 9 open well
    // The end of a game.
    this.climbed = false;       // a level up
    this.champion = false;      // the last level is beaten
    // The movement on the screen.
    this.movement = '';         // think, sow, take, again, sweep, end, or tip: a rule, the first time it matters
    this.caught = 0;
    this.choice = -1;           // the watch's pit
    this.then = '';             // what a tip interrupted
    this.deaf = -1e9;           // until then a press was meant for what was on the screen before
    this.started = 0;
    this.length = 1;
    this.load();
  }

  load() {
    const kept = this.read(), whole = (n, most) => Number.isInteger(n) && n >= 0 && n <= most ? n : 0;
    if (!kept || typeof kept !== 'object') return;
    this.level = whole(kept.level, 8);
    this.row = whole(kept.row, 1e9);
    this.seen = whole(kept.seen, 15);
    this.starts = whole(kept.starts, 1);
    for (let i = 0; i < 2; i++) if (Board.isGame(kept.games?.[i])) this.games[i] = Board.unpack(kept.games[i]);
    if ([0, 1].includes(kept.last) && this.games[kept.last]) this.enter(kept.last === 1);         // a game that was left goes on at once
  }

  // Only between two moves: a hand full of seeds isn't kept.
  save() {
    const last = this.board && this.practice < 0 && ['play', 'pause'].includes(this.mode) ? (this.two ? 1 : 0) : -1;
    const { level, row, seen, starts, games } = this;
    this.write({ level, row, seen, starts, last, games: games.map(b => b && b.pack()) });
  }

  // The page goes away, perhaps for good: keeps the game as it will be after the move that is under way. The one on the screen stays as it
  // is, and goes on if the page comes back.
  leave() {
    if (this.mode !== 'play' || this.practice >= 0) return this.save();
    const board = this.board.copy(), later = Object.assign(Object.create(Game.prototype), this, { board, games: this.games.slice() });
    later.games[this.two ? 1 : 0] = board;
    later.stop();
    later.save();
  }

  // ---- a game -------------------------------------------------------------------------------------------------------------

  // Goes on with the game that waits, or starts one.
  enter(two) {
    const game = this.games[two ? 1 : 0];
    if (!game) return this.begin(two);
    this.practice = -1;
    this.start(game, two);
  }

  begin(two) {
    const i = two ? 1 : 0, old = this.games[i];
    if (!two && old && !old.untouched()) this.row = 0;       // given up
    this.games[i] = new Board(two ? this.starts : 0);
    if (two) this.starts = 1 - this.starts;
    this.practice = -1;
    this.picks = [2, 9];
    this.start(this.games[i], two);
    this.save();
  }

  // From the page: a level to try. The games that wait stay as they are, and nothing counts.
  jump(level) {
    if (this.mode === 'play') this.stop();
    this.practice = level;
    this.picks = [2, 9];
    this.start(new Board(0), false);
  }

  start(board, two) {
    this.board = board;
    this.two = two;
    this.played = -1;
    this.movement = '';
    this.show('play');
    this.resume();
  }

  again() {
    if (this.practice >= 0) this.jump(this.practice);
    else this.begin(this.two);
  }

  // The level of the game on the screen.
  strength() {
    return this.practice >= 0 ? this.practice : this.level;
  }

  // The next move, after the first page of the rules if that was never read.
  resume() {
    if (!this.explain(0, '')) this.next();
  }

  // The next move is due.
  next() {
    const b = this.board;
    if (this.practice < 0) this.save();
    if (b.turn === 1 && !this.two) {
      this.choice = Rival.choose(b, this.strength(), this.random);
      return this.move('think', 600);
    }
    this.movement = '';
    this.ready();
  }

  // A player is on: the pit from last time is chosen, or the next one with seeds.
  ready() {
    this.chosen = this.picks[this.board.turn];
    if (!this.board.canSow(this.chosen)) this.step(1);
    this.moved = false;
    this.tapped = false;
  }

  // The next pit with seeds, to the right (1) or to the left (-1). The upper side's pits run from right to left.
  step(way) {
    const b = this.board;
    let i = this.chosen % 7;
    for (let n = 0; n < 6; n++) {
      i = (i + (b.turn === 0 ? way : -way) + 6) % 6;
      if (b.canSow(b.turn * 7 + i)) return this.pick(b.turn * 7 + i);
    }
  }

  pick(pit) {
    this.moved = true;
    this.tapped = false;
    this.chosen = pit;
    this.picks[Board.owner(pit)] = pit;
  }

  // The mouse is over this pit. True if a click would sow it.
  hover(pit) {
    if (!this.mayChoose() || !this.board.canSow(pit)) return false;
    if (pit !== this.chosen || !this.moved) this.pick(pit);
    return true;
  }

  // A click sows at once: the mouse has shown before what it brings.
  click(pit) {
    if (!this.skip() && !this.early()) this.sow(pit);
  }

  // A tap on a pit chooses it, a second one sows it. That also goes for the pit that is chosen from the start.
  touch(pit) {
    if (this.skip() || !this.board.canSow(pit)) return;
    if (this.tapped && pit === this.chosen) return this.sow(pit);
    this.pick(pit);
    this.tapped = true;
  }

  // Takes the seeds of this pit into the hand.
  sow(pit) {
    if (!this.board.canSow(pit)) return;
    this.pick(pit);
    this.played = pit;
    this.board.lift(pit);
    this.move('sow', this.pace());
  }

  // The watch sows more slowly, to be watched.
  pace() {
    return this.board.turn === 1 && !this.two ? 230 : 160;
  }

  finish() {
    const lead = this.board.lead();
    this.climbed = this.champion = false;
    if (this.practice < 0) {
      if (!this.two && lead <= 0) this.row = 0;
      else if (!this.two && this.level < 8) {
        this.level++;
        this.climbed = true;
      } else if (!this.two) {
        this.row++;
        this.champion = true;
      }
      this.games[this.two ? 1 : 0] = null;
    }
    this.movement = '';
    this.deaf = this.clock() + this.patience;
    this.show('over');
    this.save();
  }

  early() {
    return this.clock() < this.deaf;
  }

  // ---- buttons ------------------------------------------------------------------------------------------------------------

  // up, down, start, back or menu
  press(button) {
    const out = button === 'back' || button === 'menu';
    if (this.mode === 'menu') {
      if (!out) this.list(button, Game.MENU.length);
    } else if (this.mode === 'help') {
      this.page += button === 'up' ? -1 : 1;
      if (this.page < 0 || this.page >= Game.TIPS || out) this.show('menu', 2);
    } else if (this.mode === 'pause') {
      if (out) this.goOn();
      else this.list(button, Game.PAUSE.length);
    } else if (this.mode === 'over') {
      if (this.early()) return;
      if (button === 'start') this.again();
      else if (out) this.show('menu', this.two ? 1 : 0);
    } else if (this.movement === 'tip') {
      if (!this.early()) this.settle();
    } else if (out) {
      this.pause();
    } else if (!this.skip()) {
      if (button !== 'start') this.step(button === 'up' ? -1 : 1);
      else if (!this.early()) this.sow(this.chosen);
    }
  }

  // True while a player may choose a pit.
  mayChoose() {
    return this.movement === '' || (this.movement === 'again' && (this.two || this.board.turn === 0));
  }

  // A press during a movement ends it. False if a player may choose, so that the press counts.
  skip() {
    if (this.mayChoose()) {
      if (this.movement === 'again') this.settle();
      return false;
    }
    if (this.movement === 'tip' && this.early()) return true;
    if (this.movement === 'sow') while (this.board.hand > 1) this.board.drop();
    if (this.movement !== 'think') this.settle();
    return true;
  }

  pause() {
    this.stop();
    if (this.mode === 'play') this.show('pause');
  }

  goOn() {
    this.show('play');
    this.next();
  }

  show(mode, item = 0) {
    this.mode = mode;
    this.selected = item;
    this.asked = false;
  }

  list(button, size) {
    if (button === 'start') return this.choose(this.selected);
    this.point((this.selected + (button === 'up' ? size - 1 : 1)) % size);
  }

  // This row of the list, not chosen yet.
  point(item) {
    if (item !== this.selected) this.asked = false;
    this.selected = item;
  }

  // A row of the list on the screen.
  choose(item) {
    this.point(item);
    if (this.mode === 'menu') {
      if (item < 2) return this.enter(item === 1);
      this.page = 0;
      this.show('help');
    } else if (item === 0) {
      this.goOn();
    } else if (item === 2) {
      this.show('menu', this.two ? 1 : 0);
      this.save();
    } else if (this.asked || this.practice >= 0 || this.board.untouched()) {
      this.again();
    } else {
      this.asked = true;
    }
  }

  // ---- movements ----------------------------------------------------------------------------------------------------------

  move(kind, ms) {
    this.movement = kind;
    this.started = this.clock();
    this.length = ms;
  }

  // How far the movement is, 0 to 1.
  progress() {
    return Math.min(1, Math.max(0, (this.clock() - this.started) / this.length));
  }

  // Does something move, or wait for its time?
  busy() {
    return this.mode === 'play' && this.movement !== '' && this.movement !== 'tip';
  }

  // Called for every picture while something moves.
  frame() {
    if (!this.busy() || this.progress() < 1) return;
    const was = this.movement;
    this.settle();
    if (!this.movement && was !== 'again' && this.mode === 'play') this.deaf = this.clock() + this.patience / 2; // a press to hurry the last move may come too late
  }

  // What follows a movement.
  settle() {
    const b = this.board, was = this.movement;
    if (was === 'think') {
      this.sow(this.choice);
    } else if (was === 'sow') {
      b.drop();
      if (b.hand > 0) return this.move('sow', this.pace());
      this.caught = b.caught();
      if (this.caught) this.move('take', 800);
      else this.land();
    } else if (was === 'take') {
      b.take();
      if (!this.explain(2, 'take')) this.land();
    } else if (was === 'again') {
      this.next();
    } else if (was === 'sweep') {
      b.sweep();
      this.move('end', 1500);
    } else if (was === 'end') {
      this.finish();
    } else if (was === 'tip') {
      this.seen |= 1 << this.page;
      if (this.then === 'take') this.land();
      else if (this.then === 'sweep') this.move('sweep', 900);
      else this.next();
    }
  }

  // The last seed is down, and a catch is in the store.
  land() {
    const b = this.board;
    if (b.oneSideEmpty()) {
      if (!this.explain(3, 'sweep')) this.move('sweep', 900);
    } else if (!b.pass()) {
      this.next();
    } else if (!this.explain(1, 'again')) {
      if (this.two || b.turn === 0) this.ready();            // a press already counts, so the rings show for which pit
      this.move('again', 700);
    }
  }

  // Shows a rule the first time it matters. False if it was read before.
  explain(tip, then) {
    if (this.seen & (1 << tip)) return false;
    this.page = tip;
    this.then = then;
    this.deaf = this.clock() + this.patience;
    this.movement = 'tip';
    return true;
  }

  // Ends the move that is under way, at once and without showing the rest of it.
  stop() {
    const stage = this.movement === 'tip' ? this.then : this.movement;
    if (['sow', 'take', 'sweep'].includes(stage)) this.board.finish();
    this.movement = '';
    if (this.board.over) this.finish();                      // or it was the last look at the board
  }
}
if (typeof module !== 'undefined') module.exports = { Game };
