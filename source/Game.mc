import Toybox.Application;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

enum Mode {
    MODE_MENU,
    MODE_PLAY,
    MODE_PAUSE,
    MODE_OVER,
    MODE_HELP
}

// What is under way on the board.
enum Movement {
    MOVE_NONE, // a player chooses
    MOVE_THINK, // the watch chooses
    MOVE_SOW, // the seeds in the hand are on their way to the next place
    MOVE_TAKE, // the last seed and those across go to the store
    MOVE_AGAIN, // the same side plays once more
    MOVE_SWEEP, // what is left goes to its owner
    MOVE_END, // the last look at the board
    MOVE_TIP // a rule, the first time it matters
}

// What happens on which press. GameView draws it, GameDelegate passes on buttons and taps.
class Game {

    static const MENU = [Rez.Strings.Play, Rez.Strings.TwoPlayers, Rez.Strings.HowToPlay] as Array<ResourceId>;
    static const PAUSE = [Rez.Strings.GoOn, Rez.Strings.StartAgain, Rez.Strings.MainMenu, Rez.Strings.Leave] as Array<ResourceId>;
    static const ASK = [Rez.Strings.GoOn, Rez.Strings.EndThis, Rez.Strings.MainMenu, Rez.Strings.Leave] as Array<ResourceId>;
    static const TIPS = 4; // the pages of rules: the basics, once more, a catch, the end
    private const KEYS = ["alone", "two"] as Array<String>;

    var mode as Mode = MODE_MENU;
    var selected as Number = 0;
    var board as Board?;
    var two as Boolean = false; // two players on one watch
    var chosen as Number = 0; // the pit that Start sows
    var moved as Boolean = false; // the player chose it, not the game
    var tapped as Boolean = false; // with a tap, so that a second tap sows it
    var played as Number = -1; // the pit that was sown last
    var page as Number = 0; // of the rules
    var asked as Boolean = false; // "Start again" was pressed once: it ends the game, so it takes a second press
    var keeps as Boolean = true; // the demo and the tests keep nothing
    var patience as Number = 600; // for so many ms a new page or the end of a game ignores presses that were meant for the board

    // Kept between games.
    var level as Number = 0; // 0 to 8
    var row as Number = 0; // wins in a row on the last level
    var seen as Number = 0; // a bit for each page of rules that a press has closed
    private var _starts as Number = 0; // two players take turns to start
    private var _picks as Array<Number> = [2, 9] as Array<Number>; // the pit that each side chose last; 2 and 9 open well
    private var _games as Array<Board?> = [null, null] as Array<Board?>; // the game against the watch and the one for two wait here

    // The end of a game.
    var climbed as Boolean = false; // a level up
    var champion as Boolean = false; // the last level is beaten

    // The movement on the screen.
    var movement as Movement = MOVE_NONE;
    var caught as Number = 0;
    private var _rival as Rival?;
    private var _then as Movement = MOVE_NONE; // what a tip interrupted
    private var _deaf as Number = 0; // until then a press was meant for what was on the screen before
    private var _started as Number = 0;
    private var _length as Number = 1;
    private var _timer as Timer.Timer = new Timer.Timer();

    function initialize() {
        Math.srand(System.getTimer() + Time.now().value());
        var kept = Application.Storage.getValue("kept");
        if (!(kept instanceof Lang.Array) || kept.size() != 5) {
            return;
        }
        level = (kept[0] as Number) % 9;
        row = kept[1] as Number;
        seen = kept[2] as Number;
        _starts = kept[3] as Number;
        for (var i = 0; i < 2; i++) {
            var game = Application.Storage.getValue(KEYS[i]);
            if (Board.isGame(game)) {
                _games[i] = Board.unpack(game as Array);
            }
        }
        // A game that was left goes on at once.
        var last = kept[4] as Number;
        if (last >= 0 && _games[last] != null) {
            open(last == 1);
        }
    }

    // Called when a game starts or ends and when the app closes, not on every move.
    function keepGames() as Void {
        if (!keeps) {
            return;
        }
        var last = -1;
        if (board != null && (mode == MODE_PLAY || mode == MODE_PAUSE)) {
            finishAll();
            if ((board as Board).over) { // closed during the last look at the board
                finish();
                return;
            }
            last = two ? 1 : 0;
        }
        for (var i = 0; i < 2; i++) {
            var game = _games[i];
            if (game == null) {
                Application.Storage.deleteValue(KEYS[i]);
            } else {
                Application.Storage.setValue(KEYS[i], game.pack() as Array<Application.Storage.ValueType>);
            }
        }
        Application.Storage.setValue("kept", [level, row, seen, _starts, last] as Array<Application.Storage.ValueType>);
    }

    function waiting(forTwo as Boolean) as Board? {
        return _games[forTwo ? 1 : 0];
    }

    // ---- a game -----------------------------------------------------------------------------------------------------

    // Goes on with the game that waits, or starts one.
    private function open(forTwo as Boolean) as Void {
        var game = waiting(forTwo);
        if (game == null) {
            begin(forTwo);
            return;
        }
        two = forTwo;
        board = game;
        played = -1;
        show(MODE_PLAY, 0);
        resume();
    }

    private function begin(forTwo as Boolean) as Void {
        var old = waiting(forTwo);
        if (!forTwo && old != null && !old.untouched()) { // given up
            row = 0;
        }
        var b = new Board(forTwo ? _starts : 0);
        if (forTwo) {
            _starts = 1 - _starts;
        }
        _games[forTwo ? 1 : 0] = b;
        two = forTwo;
        board = b;
        played = -1;
        _picks = [2, 9] as Array<Number>;
        movement = MOVE_NONE;
        show(MODE_PLAY, 0);
        keepGames();
        resume();
    }

    // The next move, after the first page of the rules if that was never read.
    private function resume() as Void {
        if (!explain(0, MOVE_NONE)) {
            turn();
        }
    }

    // For the demo and the tests: this game, and nothing is kept.
    function play(b as Board, forTwo as Boolean) as Void {
        keeps = false;
        seen = 15;
        _deaf = 0;
        _games = [null, null] as Array<Board?>;
        _games[forTwo ? 1 : 0] = b;
        _picks = [2, 9] as Array<Number>;
        two = forTwo;
        board = b;
        played = -1;
        show(MODE_PLAY, 0);
        turn();
    }

    // The next move is due.
    private function turn() as Void {
        var b = board as Board;
        _timer.stop();
        if (b.turn == 1 && !two) {
            _rival = new Rival(b, Rival.LEVELS[level][0], Rival.LEVELS[level][1]);
            move(MOVE_THINK, 600);
            return;
        }
        movement = MOVE_NONE;
        ready();
        WatchUi.requestUpdate();
    }

    // A player is on: the pit from last time is chosen, or the next one with seeds.
    private function ready() as Void {
        var b = board as Board;
        chosen = _picks[b.turn];
        if (!b.canSow(chosen)) {
            step(1);
        }
        moved = false;
        tapped = false;
    }

    // Back on the screen after a message or another app: keepGames ended the movement.
    function wake() as Void {
        if (mode == MODE_PLAY && movement == MOVE_NONE) {
            resume();
        }
    }

    // The next pit with seeds, to the right (1) or to the left (-1). The upper side's pits run from right to left.
    private function step(way as Number) as Void {
        var b = board as Board;
        var i = chosen % 7;
        for (var n = 0; n < 6; n++) {
            i = (i + (b.turn == 0 ? way : -way) + 6) % 6;
            if (b.canSow(b.turn * 7 + i)) {
                choosePit(b.turn * 7 + i);
                break;
            }
        }
    }

    private function choosePit(pit as Number) as Void {
        moved = true;
        tapped = false;
        chosen = pit;
        _picks[Board.owner(pit)] = pit;
        WatchUi.requestUpdate();
    }

    // A tap on a pit chooses it, a second one sows it. That also goes for the pit that is chosen from the start.
    function touch(pit as Number) as Void {
        if (skip() || !(board as Board).canSow(pit)) {
            return;
        }
        if (tapped && pit == chosen) {
            sow(pit);
        } else {
            choosePit(pit);
            tapped = true;
        }
    }

    // Takes the seeds of this pit into the hand.
    function sow(pit as Number) as Void {
        var b = board as Board;
        if (!b.canSow(pit)) {
            return;
        }
        choosePit(pit);
        played = pit;
        b.lift(pit);
        move(MOVE_SOW, pace());
    }

    // The watch sows more slowly, to be watched.
    private function pace() as Number {
        return (board as Board).turn == 1 && !two ? 230 : 160;
    }

    private function finish() as Void {
        var lead = (board as Board).lead();
        climbed = false;
        champion = false;
        if (!two) {
            if (lead > 0 && level == 8) {
                row++;
                champion = true;
            } else if (lead > 0) {
                level++;
                climbed = true;
            } else {
                row = 0;
            }
        }
        _games[two ? 1 : 0] = null;
        movement = MOVE_NONE;
        _timer.stop();
        _deaf = System.getTimer() + patience;
        show(MODE_OVER, 0);
        keepGames();
    }

    private function early() as Boolean {
        return System.getTimer() < _deaf;
    }

    // ---- buttons and taps -------------------------------------------------------------------------------------------

    // :up, :down, :start, :back or :menu. False hands the press to the watch: Back in the menu leaves the game.
    function press(button as Symbol) as Boolean {
        switch (mode) {
            case MODE_MENU:
                if (button == :back) {
                    return false;
                }
                list(button, MENU.size());
                break;
            case MODE_HELP:
                turnPage(button);
                break;
            case MODE_PAUSE:
                if (button == :back || button == :menu) {
                    goOn();
                } else {
                    list(button, PAUSE.size());
                }
                break;
            case MODE_OVER:
                if (early()) {
                    break;
                }
                if (button == :start) {
                    begin(two);
                } else if (button == :back || button == :menu) {
                    show(MODE_MENU, two ? 1 : 0);
                }
                break;
            default:
                pressInGame(button);
        }
        return true;
    }

    private function pressInGame(button as Symbol) as Void {
        if (movement == MOVE_TIP) {
            if (!early()) {
                settle();
            }
        } else if (button == :back || button == :menu) {
            pause();
        } else if (!skip()) {
            if (button == :start) {
                if (!early()) {
                    sow(chosen);
                }
            } else {
                step(button == :up ? -1 : 1);
            }
        }
    }

    // True while a player may choose a pit.
    function mayChoose() as Boolean {
        return movement == MOVE_NONE || (movement == MOVE_AGAIN && (two || (board as Board).turn == 0));
    }

    // A press during a movement ends it. False if a player may choose, so that the press counts.
    function skip() as Boolean {
        if (mayChoose()) {
            if (movement == MOVE_AGAIN) {
                settle();
            }
            return false;
        }
        if (movement == MOVE_SOW) {
            var b = board as Board;
            while (b.hand > 1) {
                b.drop();
            }
        }
        if (movement != MOVE_THINK) {
            settle();
        }
        return true;
    }

    private function pause() as Void {
        finishMove();
        if ((board as Board).over) {
            finish();
            return;
        }
        movement = MOVE_NONE;
        _rival = null;
        _timer.stop();
        show(MODE_PAUSE, 0);
    }

    private function goOn() as Void {
        show(MODE_PLAY, 0);
        turn();
    }

    private function turnPage(button as Symbol) as Void {
        page += button == :up ? -1 : 1;
        if (page < 0 || page >= TIPS || button == :back || button == :menu) {
            show(MODE_MENU, 2);
        }
        WatchUi.requestUpdate();
    }

    private function show(next as Mode, item as Number) as Void {
        mode = next;
        selected = item;
        asked = false;
        WatchUi.requestUpdate();
    }

    private function list(button as Symbol, size as Number) as Void {
        if (button == :up) {
            selected = (selected + size - 1) % size;
        } else if (button == :down) {
            selected = (selected + 1) % size;
        } else if (button == :start) {
            choose(selected);
            return;
        }
        asked = false;
        WatchUi.requestUpdate();
    }

    // A row of the list on the screen.
    function choose(item as Number) as Void {
        selected = item;
        if (mode == MODE_MENU) {
            if (item == 2) {
                page = 0;
                show(MODE_HELP, 0);
            } else {
                open(item == 1);
            }
        } else if (item == 1) {
            if (asked || (board as Board).untouched()) {
                begin(two);
            } else {
                asked = true;
                WatchUi.requestUpdate();
            }
        } else if (item == 2) {
            show(MODE_MENU, two ? 1 : 0);
        } else if (item == 3) {
            keepGames();
            System.exit();
        } else {
            goOn();
        }
    }

    // ---- movements --------------------------------------------------------------------------------------------------

    private function move(kind as Movement, ms as Number) as Void {
        movement = kind;
        _started = System.getTimer();
        _length = ms;
        _timer.start(method(:onFrame), 50, true);
        WatchUi.requestUpdate();
    }

    // How far the movement is, 0 to 1.
    function progress() as Float {
        var p = (System.getTimer() - _started).toFloat() / _length;
        return p > 1.0 ? 1.0 : p;
    }

    function onFrame() as Void {
        if (movement == MOVE_THINK) {
            think();
        } else if (progress() < 1.0) {
            WatchUi.requestUpdate();
        } else {
            var was = movement;
            settle();
            if (movement == MOVE_NONE && was != MOVE_AGAIN && mode == MODE_PLAY) { // a press to hurry the last move may come too late
                _deaf = System.getTimer() + patience / 2;
            }
        }
    }

    // A slice of the watch's thinking, short enough for slow watches.
    private function think() as Void {
        var rival = _rival;
        if (rival == null) {
            return;
        }
        var until = System.getTimer() + 30;
        for (var i = 0; i < 5 && !rival.think(20) && System.getTimer() < until; i++) {
        }
        if (rival.choice >= 0 && progress() >= 1.0) {
            _rival = null;
            sow(rival.choice);
        }
    }

    // What follows a movement.
    private function settle() as Void {
        var b = board as Board;
        switch (movement) {
            case MOVE_SOW:
                b.drop();
                if (b.hand > 0) {
                    move(MOVE_SOW, pace());
                    return;
                }
                caught = b.caught();
                if (caught > 0) {
                    move(MOVE_TAKE, 800);
                } else {
                    land();
                }
                break;
            case MOVE_TAKE:
                b.take();
                if (!explain(2, MOVE_TAKE)) {
                    land();
                }
                break;
            case MOVE_AGAIN:
                turn();
                break;
            case MOVE_SWEEP:
                b.sweep();
                move(MOVE_END, 1500);
                break;
            case MOVE_END:
                finish();
                break;
            case MOVE_TIP:
                seen |= 1 << page;
                if (_then == MOVE_TAKE) {
                    land();
                } else if (_then == MOVE_SWEEP) {
                    move(MOVE_SWEEP, 900);
                } else {
                    turn();
                }
                break;
        }
    }

    // The last seed is down, and a catch is in the store.
    private function land() as Void {
        var b = board as Board;
        if (b.oneSideEmpty()) {
            if (!explain(3, MOVE_SWEEP)) {
                move(MOVE_SWEEP, 900);
            }
        } else if (!b.pass()) {
            turn();
        } else if (!explain(1, MOVE_AGAIN)) {
            if (two || b.turn == 0) {
                ready(); // a press already counts, so the rings show for which pit
            }
            move(MOVE_AGAIN, 700);
        }
    }

    // Shows a rule the first time it matters. False if it was read before.
    private function explain(tip as Number, then as Movement) as Boolean {
        if ((seen & (1 << tip)) != 0) {
            return false;
        }
        page = tip;
        _then = then;
        _deaf = System.getTimer() + patience;
        movement = MOVE_TIP;
        _timer.stop();
        WatchUi.requestUpdate();
        return true;
    }

    // The move that is under way, at once and without showing the rest of it.
    private function finishMove() as Void {
        var b = board as Board;
        var stage = movement == MOVE_TIP ? _then : movement;
        if (stage != MOVE_SOW && stage != MOVE_TAKE && stage != MOVE_SWEEP) {
            return;
        }
        while (b.hand > 0) {
            b.drop();
        }
        b.take();
        if (b.oneSideEmpty()) {
            b.sweep();
        } else {
            b.pass();
        }
    }

    private function finishAll() as Void {
        finishMove();
        movement = MOVE_NONE;
        _rival = null;
        _timer.stop();
    }

    function stopTimer() as Void {
        _timer.stop();
    }
}
