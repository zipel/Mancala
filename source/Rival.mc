import Toybox.Lang;
import Toybox.Math;

// The opponent. It looks a few moves ahead, a slice at a time: a watch stops an app that computes for too long. Has to value moves
// exactly like tools/rules.c.
class Rival {

    // For each level: how many moves it looks ahead, and how often in a hundred it plays anything.
    static const LEVELS = [[1, 80], [1, 50], [1, 25], [1, 0], [2, 15], [2, 0], [3, 0], [4, 0], [5, 0]] as Array<Array<Number> >;
    static const NONE = 99999;

    var choice as Number = -1; // the pit, once it has decided
    var worths as Array<Number> = [NONE, NONE, NONE, NONE, NONE, NONE] as Array<Number>; // of each move, to the lower side
    private var _side as Number;
    private var _ahead as Number;

    // The moves it is thinking about, one after the other: the seeds, who plays, the pit to try next, the best so far, and the
    // limits beyond which the other side wouldn't let it come to this.
    private var _seeds as Array<Array<Number> > = [] as Array<Array<Number> >;
    private var _sides as Array<Number> = [] as Array<Number>;
    private var _next as Array<Number> = [] as Array<Number>;
    private var _best as Array<Number> = [] as Array<Number>;
    private var _low as Array<Number> = [] as Array<Number>;
    private var _high as Array<Number> = [] as Array<Number>;
    private var _depth as Number = 0;

    function initialize(board as Board, ahead as Number, slips as Number) {
        _side = board.turn;
        _ahead = ahead;
        for (var i = 0; i < ahead; i++) {
            _seeds.add(board.seeds);
            _sides.add(_side);
            _next.add(5);
            _best.add(0);
            _low.add(-NONE);
            _high.add(NONE);
        }
        var can = [] as Array<Number>;
        for (var i = 0; i < 6; i++) {
            if (board.seeds[_side * 7 + i] > 0) {
                can.add(_side * 7 + i);
            }
        }
        if (can.size() == 1 || any(100) < slips) {
            choice = can[any(can.size())];
        }
    }

    private function any(n as Number) as Number {
        return (Math.rand() & 0x3FFFFFFF) % n;
    }

    // Looks at so many positions more. True once it has decided.
    function think(positions as Number) as Boolean {
        while (choice < 0 && positions > 0) {
            var d = _depth;
            var i = _next[d];
            if (i < 0 || _low[d] >= _high[d]) {
                if (d == 0) {
                    decide();
                } else {
                    _depth = d - 1;
                    count(d - 1, _best[d]);
                }
                continue;
            }
            _next[d] = i - 1;
            var side = _sides[d];
            var pit = side * 7 + i;
            if (_seeds[d][pit] == 0) {
                continue;
            }
            positions--;
            var p = _seeds[d].slice(0, null);
            var then = Board.sow(p, side, pit);
            if (then < 0) {
                count(d, (p[6] - p[13]) * 100);
            } else if (d + 1 == _ahead) {
                count(d, (p[6] - p[13]) * 4);
            } else {
                _depth = d + 1;
                _seeds[d + 1] = p;
                _sides[d + 1] = then;
                _next[d + 1] = 5;
                _best[d + 1] = then == 0 ? -NONE : NONE;
                _low[d + 1] = d == 0 ? -NONE : _low[d];
                _high[d + 1] = d == 0 ? NONE : _high[d];
            }
        }
        return choice >= 0;
    }

    // The move it just tried at this depth is worth so much.
    private function count(d as Number, worth as Number) as Void {
        if (d == 0) {
            worths[_next[0] + 1] = worth;
        } else if (_sides[d] == 0) {
            if (worth > _best[d]) {
                _best[d] = worth;
            }
            if (worth > _low[d]) {
                _low[d] = worth;
            }
        } else {
            if (worth < _best[d]) {
                _best[d] = worth;
            }
            if (worth < _high[d]) {
                _high[d] = worth;
            }
        }
    }

    // One of the best moves, at random.
    private function decide() as Void {
        var best = [] as Array<Number>;
        var top = 0;
        for (var i = 0; i < 6; i++) {
            if (worths[i] == NONE) {
                continue;
            }
            var worth = _side == 0 ? worths[i] : -worths[i];
            if (best.size() == 0 || worth > top) {
                best = [] as Array<Number>;
                top = worth;
            }
            if (worth == top) {
                best.add(_side * 7 + i);
            }
        }
        choice = best[any(best.size())];
    }
}
