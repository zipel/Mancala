import Toybox.Lang;

// The rules. Places 0 to 5 are the pits of the lower side, 6 is its store; 7 to 12 and 13 belong to the upper side. Seeds go
// round 0, 1, 2 ... 13, 0. Has to play exactly like tools/rules.c.
class Board {

    static const PLACES = 14;

    var seeds as Array<Number>;
    var turn as Number; // 0: the lower side, 1: the upper side
    var over as Boolean = false;
    // The move on the screen: the seeds still in the hand and the place where the last one fell.
    var hand as Number = 0;
    var at as Number = 0;

    function initialize(starts as Number) {
        seeds = [4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0] as Array<Number>;
        turn = starts;
    }

    // ---- a whole move, for the opponent's search ----------------------------------------------------------------------

    // Changes this list of seeds. Returns the side that plays next, or -1 at the end of the game.
    static function sow(p as Array<Number>, side as Number, pit as Number) as Number {
        var store = side == 0 ? 6 : 13;
        var skip = 19 - store; // the other store
        var n = p[pit];
        var k = pit;
        p[pit] = 0;
        while (n > 0) {
            k = k == 13 ? 0 : k + 1;
            if (k != skip) {
                p[k]++;
                n--;
            }
        }
        if (k != store && p[k] == 1 && p[12 - k] > 0 && (k > 6) == (side == 1)) {
            p[store] += 1 + p[12 - k];
            p[k] = 0;
            p[12 - k] = 0;
        }
        var low = p[0] + p[1] + p[2] + p[3] + p[4] + p[5];
        var high = p[7] + p[8] + p[9] + p[10] + p[11] + p[12];
        if (low == 0 || high == 0) {
            p[6] += low;
            p[13] += high;
            for (var i = 0; i < 6; i++) {
                p[i] = 0;
                p[7 + i] = 0;
            }
            return -1;
        }
        return k == store ? side : 1 - side;
    }

    // ---- the same move seed by seed, for the screen -------------------------------------------------------------------

    function store() as Number {
        return turn == 0 ? 6 : 13;
    }

    // Whose pit this is.
    static function owner(place as Number) as Number {
        return place > 6 ? 1 : 0;
    }

    function canSow(pit as Number) as Boolean {
        return !over && pit >= 0 && pit % 7 != 6 && owner(pit) == turn && seeds[pit] > 0;
    }

    // The place where the next seed falls.
    function after(place as Number) as Number {
        var next = (place + 1) % PLACES;
        return next == 19 - store() ? (next + 1) % PLACES : next;
    }

    // Where the last seed of this pit falls.
    function landing(pit as Number) as Number {
        var place = pit;
        for (var i = seeds[pit]; i > 0; i--) {
            place = after(place);
        }
        return place;
    }

    // The pit across from where the last seed of this pit falls, if that catches something, or -1.
    function prey(pit as Number) as Number {
        var place = landing(pit);
        if (seeds[pit] == 0 || seeds[pit] > 13 || place % 7 == 6 || owner(place) != turn || (place != pit && seeds[place] > 0)) {
            return -1;
        }
        // Coming round to the own side again, the seeds have left one across.
        return place <= pit || seeds[12 - place] > 0 ? 12 - place : -1;
    }

    // How many seeds this pit would catch, its last one included.
    function bounty(pit as Number) as Number {
        var across = prey(pit);
        return across < 0 ? 0 : 1 + seeds[across] + (landing(pit) <= pit ? 1 : 0); // on the way round it drops one there
    }

    function lift(pit as Number) as Void {
        hand = seeds[pit];
        seeds[pit] = 0;
        at = pit;
    }

    function drop() as Void {
        at = after(at);
        seeds[at]++;
        hand--;
    }

    // How many seeds the last one takes, itself included.
    function caught() as Number {
        if (at == 6 || at == 13 || owner(at) != turn || seeds[at] != 1 || seeds[12 - at] == 0) {
            return 0;
        }
        return 1 + seeds[12 - at];
    }

    function take() as Void {
        var n = caught();
        if (n > 0) {
            seeds[store()] += n;
            seeds[12 - at] = 0;
            seeds[at] = 0;
        }
    }

    // Is this a new game?
    function untouched() as Boolean {
        for (var i = 0; i < PLACES; i++) {
            if (seeds[i] != (i % 7 == 6 ? 0 : 4)) {
                return false;
            }
        }
        return true;
    }

    // The seeds left on one side.
    function left(side as Number) as Number {
        var sum = 0;
        for (var i = 0; i < 6; i++) {
            sum += seeds[side * 7 + i];
        }
        return sum;
    }

    function oneSideEmpty() as Boolean {
        return left(0) == 0 || left(1) == 0;
    }

    // The end: what is left goes to its owner.
    function sweep() as Void {
        for (var side = 0; side < 2; side++) {
            seeds[side * 7 + 6] += left(side);
            for (var i = 0; i < 6; i++) {
                seeds[side * 7 + i] = 0;
            }
        }
        over = true;
    }

    // The last seed is down and nothing is left to take. True if the same side plays again.
    function pass() as Boolean {
        if (at == store()) {
            return true;
        }
        turn = 1 - turn;
        return false;
    }

    // By how much the lower side leads.
    function lead() as Number {
        return seeds[6] - seeds[13];
    }

    // ---- keeping ----------------------------------------------------------------------------------------------------

    function pack() as Array {
        return [seeds.slice(0, null), turn] as Array;
    }

    // Can this be unpacked?
    static function isGame(kept as Object?) as Boolean {
        if (!(kept instanceof Lang.Array) || kept.size() != 2) {
            return false;
        }
        var places = kept[0] as Object?;
        if (places instanceof Lang.Array) {
            return places.size() == PLACES;
        }
        return false;
    }

    static function unpack(kept as Array) as Board {
        var b = new Board(kept[1] as Number);
        b.seeds = (kept[0] as Array<Number>).slice(0, null);
        return b;
    }
}
