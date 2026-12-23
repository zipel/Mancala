/* The rules of Mancala, the same as source/Board.mc on the watch, and its opponent, which values moves like tools/rules.c.
   Places 0 to 5 are the pits of the lower side, 6 is its store; 7 to 12 and 13 belong to the upper side. Seeds go round 0, 1 ... 13, 0.
   tools/test.js replays the games that the watch's own tests replay. */
class Board {
  static PLACES = 14;

  constructor(starts = 0) {
    this.seeds = [4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0];
    this.turn = starts;         // 0: the lower side, 1: the upper side
    this.over = false;
    // The move on the screen: the seeds still in the hand and the place where the last one fell.
    this.hand = 0;
    this.at = 0;
  }

  store() {
    return this.turn === 0 ? 6 : 13;
  }

  // Whose pit this is.
  static owner(place) {
    return place > 6 ? 1 : 0;
  }

  canSow(pit) {
    return !this.over && pit >= 0 && pit % 7 !== 6 && Board.owner(pit) === this.turn && this.seeds[pit] > 0;
  }

  // The place where the next seed falls: not into the other side's store.
  after(place) {
    const next = (place + 1) % Board.PLACES;
    return next === 19 - this.store() ? (next + 1) % Board.PLACES : next;
  }

  // Where the last seed of this pit falls.
  landing(pit) {
    let place = pit;
    for (let i = this.seeds[pit]; i > 0; i--) place = this.after(place);
    return place;
  }

  // The pit across from where the last seed of this pit falls, if that catches something, or -1.
  prey(pit) {
    const place = this.landing(pit), n = this.seeds[pit];
    if (n === 0 || n > 13 || place % 7 === 6 || Board.owner(place) !== this.turn || (place !== pit && this.seeds[place] > 0)) return -1;
    return place <= pit || this.seeds[12 - place] > 0 ? 12 - place : -1;      // on the way round, the seeds have left one across
  }

  // How many seeds this pit would catch, its last one included.
  bounty(pit) {
    const across = this.prey(pit);
    return across < 0 ? 0 : 1 + this.seeds[across] + (this.landing(pit) <= pit ? 1 : 0);
  }

  lift(pit) {
    this.hand = this.seeds[pit];
    this.seeds[pit] = 0;
    this.at = pit;
  }

  drop() {
    this.at = this.after(this.at);
    this.seeds[this.at]++;
    this.hand--;
  }

  // How many seeds the last one takes, itself included.
  caught() {
    const { at, seeds } = this;
    return at % 7 === 6 || Board.owner(at) !== this.turn || seeds[at] !== 1 || seeds[12 - at] === 0 ? 0 : 1 + seeds[12 - at];
  }

  take() {
    const n = this.caught();
    if (!n) return;
    this.seeds[this.store()] += n;
    this.seeds[12 - this.at] = this.seeds[this.at] = 0;
  }

  // Is this a new game?
  untouched() {
    return this.seeds.every((n, i) => n === (i % 7 === 6 ? 0 : 4));
  }

  // The seeds left on one side.
  left(side) {
    return this.seeds.slice(side * 7, side * 7 + 6).reduce((a, b) => a + b);
  }

  oneSideEmpty() {
    return this.left(0) === 0 || this.left(1) === 0;
  }

  // The end: what is left goes to its owner.
  sweep() {
    for (const side of [0, 1]) {
      this.seeds[side * 7 + 6] += this.left(side);
      this.seeds.fill(0, side * 7, side * 7 + 6);
    }
    this.over = true;
  }

  // The last seed is down and nothing is left to take. True if the same side plays again.
  pass() {
    if (this.at === this.store()) return true;
    this.turn = 1 - this.turn;
    return false;
  }

  // A whole move at once, or the rest of one.
  finish() {
    while (this.hand > 0) this.drop();
    this.take();
    if (this.oneSideEmpty()) this.sweep();
    else this.pass();
  }

  // By how much the lower side leads.
  lead() {
    return this.seeds[6] - this.seeds[13];
  }

  copy() {
    return Object.assign(new Board(this.turn), this, { seeds: this.seeds.slice() });
  }

  // ---- keeping ----------------------------------------------------------------------------------------------------------

  pack() {
    return [this.seeds.slice(), this.turn];
  }

  // Can this be unpacked? What a browser kept may be from another version, or broken.
  static isGame(kept) {
    return Array.isArray(kept) && kept.length === 2 && [0, 1].includes(kept[1]) && Array.isArray(kept[0]) && kept[0].length === Board.PLACES
      && kept[0].every(n => Number.isInteger(n) && n >= 0) && kept[0].reduce((a, b) => a + b) === 48 && !Board.unpack(kept).oneSideEmpty();
  }

  static unpack(kept) {
    return Object.assign(new Board(kept[1]), { seeds: kept[0].slice() });
  }
}

const Rival = {
  // For each level: how many moves it looks ahead, and how often in a hundred it plays anything.
  LEVELS: [[1, 80], [1, 50], [1, 25], [1, 0], [2, 15], [2, 0], [3, 0], [4, 0], [5, 0]],

  // What a position is worth to the lower side, looking so many moves ahead. A second move in a row counts as one more.
  worth(board, ahead, low = -99999, high = 99999) {
    if (board.over) return board.lead() * 100;
    if (!ahead) return board.lead() * 4;
    let best = board.turn ? 99999 : -99999;
    for (let i = 5; i >= 0 && low < high; i--) {
      const x = Rival.after(board, i, ahead, low, high);
      if (x === null) continue;
      if (board.turn) high = Math.min(high, best = Math.min(best, x));
      else low = Math.max(low, best = Math.max(best, x));
    }
    return best;
  },

  // The same after sowing the pit with this number, 0 to 5, or null if it is empty.
  after(board, i, ahead, low, high) {
    const b = board.copy(), pit = b.turn * 7 + i;
    if (!b.canSow(pit)) return null;
    b.lift(pit);
    b.finish();
    return Rival.worth(b, ahead - 1, low, high);
  },

  worths(board, ahead) {
    return [0, 1, 2, 3, 4, 5].map(i => Rival.after(board, i, ahead));
  },

  // A pit: one of the best, at random. random() is 0 to 1.
  choose(board, level, random) {
    const [ahead, slips] = Rival.LEVELS[level], any = list => list[Math.floor(random() * list.length)];
    let can = [0, 1, 2, 3, 4, 5].filter(i => board.canSow(board.turn * 7 + i));
    if (can.length > 1 && random() * 100 >= slips) {
      const worths = Rival.worths(board, ahead).map(x => x === null ? -Infinity : board.turn ? -x : x), top = Math.max(...worths);
      can = can.filter(i => worths[i] === top);
    }
    return board.turn * 7 + any(can);
  },
};
if (typeof module !== 'undefined') module.exports = { Board, Rival };
