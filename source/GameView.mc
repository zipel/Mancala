import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Draws the game. The places lie in a ring round the dial: the lower side's pits from left to right along the bottom, its store at
// 3 o'clock, the upper side's pits from right to left along the top, its store at 9 o'clock.
class GameView extends Sheet {

    // On a screen of 454 pixels: how far the pits, the stores and the numbers are from the middle; the size of a pit, a store, a seed.
    private const RING = 178;
    private const STORES = 150;
    private const COUNTS = 124;
    private const PIT = 36;
    private const WIDE = 129;
    private const SEED = 9;
    private const MOST = 14; // seeds drawn in a pit; the number tells the rest

    private var _game as Game;
    private var _digits as Array<Graphics.FontType> = [] as Array<Graphics.FontType>; // small to very large
    private var _spots as Array<Array<Number> > = [] as Array<Array<Number> >; // the middle of each place
    private var _counts as Array<Array<Number> > = [] as Array<Array<Number> >; // and of its number
    private var _heaps as Array<Array<Number> > = [] as Array<Array<Number> >; // how 0, 1, 2 ... seeds lie: x, y, x, y ...

    function initialize(game as Game) {
        Sheet.initialize();
        _game = game;
    }

    function layOut(width as Number) as Void {
        Sheet.layOut(width);
        _digits = [WatchUi.loadResource(Rez.Fonts.DigitsS) as Graphics.FontType, WatchUi.loadResource(Rez.Fonts.DigitsM) as Graphics.FontType,
            WatchUi.loadResource(Rez.Fonts.DigitsL) as Graphics.FontType, WatchUi.loadResource(Rez.Fonts.DigitsXL) as Graphics.FontType] as Array<Graphics.FontType>;
        _spots = [] as Array<Array<Number> >;
        _counts = [] as Array<Array<Number> >;
        for (var i = 0; i < Board.PLACES; i++) {
            _spots.add(around(i, i % 7 == 6 ? STORES : RING));
            _counts.add(around(i, COUNTS));
        }
        _heaps = [] as Array<Array<Number> >;
        for (var n = 0; n <= MOST; n++) {
            _heaps.add(heap(n));
        }
    }

    function onShow() as Void {
        _game.wake();
    }

    function onHide() as Void {
        _game.keepGames();
        _game.stopTimer();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        clean(dc);
        switch (_game.mode) {
            case MODE_MENU:
                drawMenu(dc);
                break;
            case MODE_PAUSE:
                drawPause(dc);
                break;
            case MODE_OVER:
                drawOver(dc);
                break;
            case MODE_HELP:
                drawPage(dc, _game.page);
                break;
            default:
                if (_game.movement == MOVE_TIP) {
                    drawPage(dc, _game.page);
                } else {
                    drawBoard(dc);
                }
        }
    }

    // ---- places -----------------------------------------------------------------------------------------------------

    // The point at this place of the ring, also between two places, so far from the middle.
    private function around(place as Numeric, far as Numeric) as Array<Number> {
        var a = (place - 6) * 2 * Math.PI / Board.PLACES;
        return [middle + u(far * Math.cos(a)), middle - u(far * Math.sin(a))] as Array<Number>;
    }

    // Seeds lie in one ring, two rings, or a ring round a single one, so that they never cover each other.
    private function heap(n as Number) as Array<Number> {
        var inner = n < 6 ? n : (n < 9 ? 1 : (n == 9 ? 2 : (n < 13 ? 3 : 4)));
        var near = [0, 0, 10, 11.5, 14, 17][inner] as Numeric;
        var far = n < 8 ? 19 : (n == 8 ? 21 : (n < 11 ? 25 : 27));
        var spots = [] as Array<Number>;
        for (var i = 0; i < n; i++) {
            var a = i < inner ? 2 * Math.PI * i / inner + 0.6 * n : 2 * Math.PI * (i - inner) / (n - inner) + 0.6 * n + 0.4;
            var r = i < inner ? near : far;
            spots.add(u(r * Math.cos(a)));
            spots.add(u(r * Math.sin(a)));
        }
        return spots;
    }

    // Seeds that lie here. Which colours they have depends on the place, so a pit keeps its look.
    private function drawSeeds(dc as Graphics.Dc, x as Number, y as Number, n as Number, place as Number) as Void {
        var spots = _heaps[n > MOST ? MOST : n];
        var r = pen(n < 9 ? SEED : SEED - 1, 3); // many seeds are a little smaller
        for (var i = 0; i < spots.size(); i += 2) {
            disc(dc, x + spots[i], y + spots[i + 1], r, look.seed(place * 3 + i / 2));
        }
        if (look.amoled) { // glass
            dc.setColor(0xFFFFFF, Graphics.COLOR_TRANSPARENT);
            for (var i = 0; i < spots.size(); i += 2) {
                dc.fillCircle(x + spots[i] - u(3), y + spots[i + 1] - u(3), pen(2, 1));
            }
        }
    }

    // ---- the board --------------------------------------------------------------------------------------------------

    private function drawBoard(dc as Graphics.Dc) as Void {
        var b = _game.board as Board;
        var moving = _game.movement;
        var t = _game.progress();
        var free = _game.mayChoose();
        var target = free ? b.landing(_game.chosen) : -1;
        var prey = free ? b.prey(_game.chosen) : -1;
        var flying = moving == MOVE_TAKE ? (t < 0.4 ? 0.0 : (t - 0.4) / 0.6) : (moving == MOVE_SWEEP ? t : -1.0);
        for (var i = 0; i < Board.PLACES; i++) {
            if (i % 7 == 6) {
                drawStore(dc, i, b.seeds[i], i == target || (moving == MOVE_AGAIN && i == b.at));
                continue;
            }
            var leaves = moving == MOVE_SWEEP || (moving == MOVE_TAKE && (i == b.at || i == 12 - b.at));
            var mark = free && i == _game.chosen ? 5 : (i == target || (leaves && moving == MOVE_TAKE) ? 2 : 0);
            drawPit(dc, i, leaves ? 0 : b.seeds[i], mark, i == prey);
        }
        if (moving == MOVE_SOW) {
            var next = b.after(b.at);
            var place = b.at + t * ((next - b.at + Board.PLACES) % Board.PLACES);
            var far = (b.at % 7 == 6 ? STORES : RING) * (1 - t) + (next % 7 == 6 ? STORES : RING) * t;
            var at = around(place, far);
            disc(dc, at[0], at[1], u(PIT - 2), look.text);
            disc(dc, at[0], at[1], u(PIT - 2) - pen(3, 1), 0x000000);
            drawSeeds(dc, at[0], at[1], b.hand, _game.played);
        } else if (flying >= 0) {
            for (var i = 0; i < Board.PLACES; i++) {
                if (i % 7 != 6 && b.seeds[i] > 0 && (moving == MOVE_SWEEP || i == b.at || i == 12 - b.at)) {
                    var from = _spots[i];
                    var to = _spots[moving == MOVE_SWEEP ? Board.owner(i) * 7 + 6 : b.store()];
                    drawSeeds(dc, from[0] + ((to[0] - from[0]) * flying).toNumber(), from[1] + ((to[1] - from[1]) * flying).toNumber(), b.seeds[i], i);
                }
            }
        }
        drawMiddle(dc, b, moving);
    }

    // mark: the width of the white ring round it, 5 if it is chosen, 2 if the last seed falls here. The ring is red if that would
    // catch these seeds.
    private function drawPit(dc as Graphics.Dc, place as Number, n as Number, mark as Number, prey as Boolean) as Void {
        var side = Board.owner(place);
        var at = _spots[place];
        var r = u(PIT);
        if (mark > 0 || prey) {
            disc(dc, at[0], at[1], r + pen(prey ? 3 : mark, 1) - pen(2, 1), prey ? look.red : look.text);
        }
        var last = place == _game.played && _game.mayChoose() && side != (_game.board as Board).turn; // the other side's last move
        disc(dc, at[0], at[1], r - pen(2, 1), mark > 0 || prey ? 0x000000 : (last ? look.sides[side] : look.rims[side]));
        disc(dc, at[0], at[1], r - (last && !prey ? pen(7, 4) : pen(5, 2)), look.bowls[side]);
        if (n > 0) {
            drawSeeds(dc, at[0], at[1], n, place);
            var by = _counts[place];
            write(dc, n.toString(), by[0], by[1], _digits[1], mark == 5 ? look.text : look.sides[side]);
        }
    }

    private function drawStore(dc as Graphics.Dc, place as Number, n as Number, marked as Boolean) as Void {
        var side = Board.owner(place);
        var left = side == 0 ? u(312) : u(13);
        var h = u(2 * PIT);
        if (marked) {
            var w = pen(5, 2);
            slab(dc, left - w, middle - h / 2 - w, u(WIDE) + 2 * w, h + 2 * w, h / 2 + w, look.text);
            w = pen(2, 1);
            slab(dc, left - w, middle - h / 2 - w, u(WIDE) + 2 * w, h + 2 * w, h / 2 + w, 0x000000);
        }
        slab(dc, left, middle - h / 2, u(WIDE), h, h / 2, look.sides[side]);
        write(dc, n.toString(), left + u(WIDE) / 2, middle, _digits[3], look.on(look.sides[side]));
    }

    // Whose turn it is, or what is happening.
    private function drawMiddle(dc as Graphics.Dc, b as Board, moving as Movement) as Void {
        var color = look.sides[b.turn];
        if (moving == MOVE_SOW) {
            write(dc, b.hand.toString(), middle, middle, _digits[3], color);
        } else if (moving == MOVE_TAKE) {
            write(dc, "+" + _game.caught, middle, middle, large, color);
        } else if (moving == MOVE_SWEEP || moving == MOVE_END) {
            block(dc, Rez.Strings.TheEnd, look.text);
        } else if (moving == MOVE_AGAIN) {
            block(dc, Rez.Strings.ExtraTurn, color);
        } else {
            block(dc, outlook(b, moving), color);
            if (_game.tapped) {
                write(dc, Rez.Strings.TapAgain, middle, middle + u(66), small, look.text);
            }
        }
    }

    // What the pit that the player just chose would bring, if that is more than usual, or whose turn it is.
    private function outlook(b as Board, moving as Movement) as String or ResourceId {
        if (_game.moved && moving == MOVE_NONE) {
            var n = b.bounty(_game.chosen);
            if (n > 0) {
                return fill(Rez.Strings.Catches, [n]);
            } else if (b.landing(_game.chosen) == b.store()) {
                return Rez.Strings.Extra;
            }
        }
        if (_game.two) {
            return b.turn == 0 ? Rez.Strings.GoldTurn : Rez.Strings.BlueTurn;
        }
        return b.turn == 0 ? Rez.Strings.YourTurn : Rez.Strings.WatchTurn;
    }

    // Two short lines in the middle, split at |.
    private function block(dc as Graphics.Dc, what as String or ResourceId, color as Number) as Void {
        var s = words(what);
        var cut = s.find("|") as Number;
        var half = dc.getFontHeight(normal) * 9 / 20;
        write(dc, s.substring(0, cut) as String, middle, middle - half, normal, color);
        write(dc, s.substring(cut + 1, s.length()) as String, middle, middle + half, normal, color);
    }

    // For Tests: the width that the widest text in the middle has, and the room for it between the stores.
    (:debug)
    function middleRoom(dc as Graphics.Dc) as Array<Number> {
        var all = [Rez.Strings.YourTurn, Rez.Strings.WatchTurn, Rez.Strings.GoldTurn, Rez.Strings.BlueTurn, Rez.Strings.ExtraTurn, Rez.Strings.TheEnd,
            Rez.Strings.Catches] as Array<ResourceId>;
        var most = 0;
        for (var i = 0; i < all.size(); i++) {
            var s = words(all[i]);
            var cut = s.find("|") as Number;
            var parts = [s.substring(0, cut) as String, s.substring(cut + 1, s.length()) as String] as Array<String>;
            for (var k = 0; k < 2; k++) {
                var w = dc.getTextWidthInPixels(parts[k], normal);
                most = w > most ? w : most;
            }
        }
        return [most, u(312) - u(13 + WIDE)] as Array<Number>;
    }

    // ---- the other screens ------------------------------------------------------------------------------------------

    private function drawMenu(dc as Graphics.Dc) as Void {
        disc(dc, middle, u(64), u(40), look.pick(0xB9824A, 0xAA5500, 0xFFFF00));
        disc(dc, middle, u(64), u(33), look.pick(0x4A2F17, 0x000000, 0x000000));
        for (var i = 0; i < 4; i++) {
            disc(dc, middle + u(i % 2 == 0 ? -13 : 13), u(i < 2 ? 51 : 77), u(11), look.seed(i));
        }
        line(dc, Rez.Strings.AppName, u(140), large, look.text);
        rows(dc, Game.MENU, _game.selected, u(208));
        var note = null as String?;
        if (_game.selected < 2) {
            var game = _game.waiting(_game.selected == 1);
            if (game != null && !game.untouched()) {
                note = fill(_game.selected == 1 ? Rez.Strings.WaitingTwo : Rez.Strings.Waiting, [game.seeds[6], game.seeds[13]]);
            } else {
                note = _game.selected == 1 ? words(Rez.Strings.OneWatch) : levelName();
            }
        }
        if (note != null) {
            line(dc, note, u(386), small, look.gold);
        }
    }

    private function levelName() as String {
        return fill(Rez.Strings.Level, [_game.level + 1]);
    }

    private function drawPause(dc as Graphics.Dc) as Void {
        line(dc, _game.two ? words(Rez.Strings.TwoPlayers) : levelName(), u(90), normal, look.gold);
        rows(dc, _game.asked ? Game.ASK : Game.PAUSE, _game.selected, u(160));
    }

    // One page of the rules, and which one it is.
    private function drawPage(dc as Graphics.Dc, page as Number) as Void {
        if (page == 0) {
            line(dc, Rez.Strings.Basics1, u(78), small, look.text);
            line(dc, Rez.Strings.Basics2, u(122), small, look.text);
            line(dc, Rez.Strings.Basics3, u(166), small, look.text);
            line(dc, Rez.Strings.Basics4, u(220), small, look.gold);
            line(dc, Rez.Strings.Basics5, u(264), small, look.gold);
            line(dc, buttons ? Rez.Strings.Buttons1 : Rez.Strings.Tap1, u(318), small, look.soft);
            line(dc, buttons ? Rez.Strings.Buttons2 : Rez.Strings.Tap2, u(362), small, look.soft);
        } else {
            var texts = rule(page);
            line(dc, texts[0], u(66), normal, look.gold);
            for (var i = 1; i < texts.size(); i++) {
                line(dc, texts[i], u(76 + 44 * i), small, look.text);
            }
            drawExample(dc, page);
        }
        if (_game.mode == MODE_HELP) {
            for (var i = 0; i < Game.TIPS; i++) {
                disc(dc, middle + u(24 * i - 12 * (Game.TIPS - 1)), u(416), pen(i == page ? 7 : 4, i == page ? 4 : 2), i == page ? look.gold : look.soft);
            }
        }
        startHint(dc);
    }

    // The title and the lines of a rule: about the player, or about the watch if that is what just happened.
    private function rule(page as Number) as Array<ResourceId> {
        var watch = _game.mode == MODE_PLAY && !_game.two && (_game.board as Board).turn == 1;
        if (page == 1) {
            return watch ? [Rez.Strings.ExtraTitle, Rez.Strings.WatchExtra1, Rez.Strings.WatchExtra2, Rez.Strings.WatchExtra3] as Array<ResourceId>
                : [Rez.Strings.ExtraTitle, Rez.Strings.Extra1, Rez.Strings.Extra2, Rez.Strings.Extra3] as Array<ResourceId>;
        }
        if (page == 2) {
            return watch ? [Rez.Strings.CatchTitle, Rez.Strings.WatchCatch1, Rez.Strings.WatchCatch2, Rez.Strings.WatchCatch3, Rez.Strings.Catch4] as Array<ResourceId>
                : [Rez.Strings.CatchTitle, Rez.Strings.Catch1, Rez.Strings.Catch2, Rez.Strings.Catch3, Rez.Strings.Catch4] as Array<ResourceId>;
        }
        return [Rez.Strings.EndTitle, Rez.Strings.End1, Rez.Strings.End2, Rez.Strings.End3, Rez.Strings.End4] as Array<ResourceId>;
    }

    // The rule as a small picture under its text, with the rings that show it on the board.
    private function drawExample(dc as Graphics.Dc, page as Number) as Void {
        var y = u(338);
        if (page == 1) { // one seed each into two pits and into the store
            drawBowl(dc, u(124), y - u(20), 0, 1, -1);
            drawBowl(dc, u(192), y - u(20), 0, 1, -1);
            slab(dc, u(292 - 54), y - u(20 + 33), u(108), u(66), u(33), look.text);
            slab(dc, u(292 - 51), y - u(20 + 30), u(102), u(60), u(30), 0x000000);
            drawLittleStore(dc, u(292), y - u(20), 0, "+1");
        } else if (page == 2) { // the last seed and those across go to the store
            drawBowl(dc, u(150), y - u(33), 1, 3, look.red);
            drawBowl(dc, u(150), y + u(33), 0, 1, look.text);
            dc.setColor(look.text, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[u(224), y], [u(206), y - u(12)], [u(206), y + u(12)]] as Array<Graphics.Point2D>);
            dc.fillRectangle(u(188), y - u(3), u(20), u(7));
            drawLittleStore(dc, u(292), y, 0, "+4");
        } else { // each side has its store
            drawLittleStore(dc, u(172), y, 1, "+3");
            drawLittleStore(dc, u(282), y, 0, "+5");
        }
    }

    private function drawBowl(dc as Graphics.Dc, x as Number, y as Number, side as Number, n as Number, ring as Number) as Void {
        if (ring >= 0) {
            disc(dc, x, y, u(28) + pen(4, 2), ring);
        }
        disc(dc, x, y, u(28), ring >= 0 ? 0x000000 : look.rims[side]);
        disc(dc, x, y, u(28) - pen(3, 1), look.bowls[side]);
        drawSeeds(dc, x, y, n, side + 1);
    }

    private function drawLittleStore(dc as Graphics.Dc, x as Number, y as Number, side as Number, label as String) as Void {
        slab(dc, x - u(48), y - u(27), u(96), u(54), u(27), look.sides[side]);
        write(dc, label, x, y, normal, look.on(look.sides[side]));
    }

    private function drawOver(dc as Graphics.Dc) as Void {
        var b = _game.board as Board;
        var lead = b.lead();
        var title = lead == 0 ? Rez.Strings.Draw : (_game.two ? (lead > 0 ? Rez.Strings.GoldWins : Rez.Strings.BlueWins)
            : (lead > 0 ? Rez.Strings.YouWin : Rez.Strings.WatchWins));
        line(dc, title, u(68), large, lead == 0 ? look.text : look.sides[lead > 0 ? 0 : 1]);
        for (var side = 0; side < 2; side++) {
            var x = middle + u(side == 0 ? -62 : 62);
            write(dc, b.seeds[side * 7 + 6].toString(), x, u(136), _digits[3], look.sides[side]);
            var who = _game.two ? (side == 0 ? Rez.Strings.Gold : Rez.Strings.Blue) : (side == 0 ? Rez.Strings.You : Rez.Strings.Watch);
            write(dc, who, x, u(180), small, look.soft);
        }
        if (!_game.two) {
            var note = levelName();
            if (_game.climbed) {
                note = fill(Rez.Strings.Beaten, [_game.level]);
            } else if (_game.champion) {
                note = _game.row > 1 ? fill(Rez.Strings.InARow, [_game.row]) : words(Rez.Strings.AllBeaten);
            }
            line(dc, note, u(232), small, _game.climbed || _game.champion ? look.green : look.soft);
            var done = _game.champion ? 9 : _game.level;
            for (var i = 0; i < 9; i++) {
                var x = middle + u(26 * (i - 4));
                disc(dc, x, u(276), pen(8, 4), i < done ? look.green : look.dim);
                if (i >= done) {
                    disc(dc, x, u(276), pen(8, 4) - pen(2, 1), 0x000000);
                }
            }
        }
        slab(dc, u(107), u(314), u(240), u(62), u(31), look.button);
        write(dc, _game.climbed ? fill(Rez.Strings.NextLevel, [_game.level + 1]) : words(Rez.Strings.PlayAgain), middle, u(345), normal, look.on(look.button));
        startHint(dc);
    }

    // ---- taps -------------------------------------------------------------------------------------------------------

    function tap(x as Number, y as Number) as Void {
        var mode = _game.mode;
        if (mode == MODE_MENU || mode == MODE_PAUSE) {
            var item = rowAt(y);
            if (item >= 0) {
                _game.choose(item);
            }
        } else if (mode == MODE_OVER) {
            if (y > u(296)) {
                _game.press(:start);
            }
        } else if (mode == MODE_HELP || _game.movement == MOVE_TIP) {
            _game.press(:start);
        } else {
            _game.touch(placeAt(x, y));
        }
    }

    // The place at this point, or -1 in the middle.
    function placeAt(x as Number, y as Number) as Number {
        var dx = x - middle;
        var dy = middle - y;
        if (dx * dx + dy * dy < u(90) * u(90)) {
            return -1;
        }
        var turns = Math.atan2(dy, dx) / (2 * Math.PI) * Board.PLACES; // 0 is 3 o'clock, against the clock
        return (Math.round(turns).toNumber() + 6 + Board.PLACES) % Board.PLACES;
    }
}
