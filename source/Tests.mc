import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Test;
import Toybox.WatchUi;

// The watch has to play and to think exactly like tools/rules.c, which recorded the games and the thoughts in resources-test/.
// Split up, as a long test trips the watchdog. ./build.sh test runs them in the simulator.
(:test)
module Replay {

    function add(sum as Number, value as Number) as Number {
        return (sum.toLong() * 31 + value).toNumber() % 1000003;
    }

    function recorded(kind as String, index as Number) as Array {
        return ((WatchUi.loadResource(Rez.JsonData.Games) as Dictionary)[kind] as Array<Array>)[index];
    }

    // A whole game, once as the opponent's search plays and once seed by seed as on the screen.
    function run(logger as Logger, index as Number) as Boolean {
        var g = recorded("games", index);
        var b = new Board(g[0] as Number);
        var p = b.seeds.slice(0, null);
        var side = b.turn;
        var moves = (g[1] as String).toCharArray();
        var sum = 1;
        for (var i = 0; i < moves.size(); i++) {
            var pit = side * 7 + moves[i].toNumber() - 48;
            if (!b.canSow(pit)) {
                logger.error(("move " + i + ": can't sow " + pit) as String);
                return false;
            }
            var goal = b.landing(pit);
            var prey = b.prey(pit);
            side = Board.sow(p, side, pit);
            b.lift(pit);
            while (b.hand > 0) {
                b.drop();
            }
            if (b.at != goal || prey != (b.caught() > 0 ? 12 - b.at : -1)) {
                logger.error(("move " + i + ": fell into " + b.at + ", not " + goal + ", prey " + prey) as String);
                return false;
            }
            b.take();
            if (b.oneSideEmpty()) {
                b.sweep();
            } else {
                b.pass();
            }
            for (var k = 0; k < Board.PLACES; k++) {
                if (b.seeds[k] != p[k]) {
                    logger.error(("move " + i + ": the screen shows something else in " + k) as String);
                    return false;
                }
                sum = add(sum, p[k]);
            }
            if (b.over != (side < 0) || (side >= 0 && b.turn != side)) {
                logger.error(("move " + i + ": the wrong side plays next") as String);
                return false;
            }
            sum = add(sum, side < 0 ? 2 : side);
        }
        if (sum != g[2] as Number || p[6] != g[3] as Number || p[13] != g[4] as Number || !b.over) {
            logger.error(("game " + index + ": " + sum + ", " + p[6] + " to " + p[13]) as String);
            return false;
        }
        return true;
    }

    // What each move is worth, however thinly the thinking is sliced.
    function think(logger as Logger, index as Number) as Boolean {
        var g = recorded("thoughts", index);
        var rival = new Rival(Board.unpack([g[0], g[1]] as Array), g[2] as Number, 0);
        var slices = 0;
        while (!rival.think(1 + index % 3 * 9)) {
            slices++;
        }
        var should = g[3] as Array<Number>;
        var top = null as Number?;
        var can = 0;
        for (var i = 0; i < 6; i++) {
            if (should[i] != Rival.NONE) {
                can++;
                var worth = g[1] as Number == 0 ? should[i] : -should[i];
                top = top == null || worth > top ? worth : top;
            }
        }
        logger.debug("slices: " + slices);
        if (can > 1 && !rival.worths.toString().equals(should.toString())) {
            logger.error(("thought " + index + ": " + rival.worths + " instead of " + should) as String);
            return false;
        }
        var chosen = should[rival.choice % 7];
        return rival.choice / 7 == g[1] as Number && (g[1] as Number == 0 ? chosen : -chosen) == top;
    }
}

(:test)
module Checks {

    function screen() as Graphics.Dc {
        var size = {:width => 120, :height => 120};
        var bitmap = null as Graphics.BufferedBitmap?;
        if ((Graphics has :createBufferedBitmap) && (Graphics has :ResourceReference) && (Graphics.ResourceReference has :get)) {
            bitmap = Graphics.createBufferedBitmap(size).get() as Graphics.BufferedBitmap;
        } else {
            bitmap = new Graphics.BufferedBitmap(size);
        }
        return bitmap.getDc();
    }

    function board(seeds as Array<Number>, turn as Number) as Board {
        return Board.unpack([seeds, turn] as Array);
    }

    // For two players, so that nothing thinks in between.
    function started(seeds as Array<Number>, turn as Number) as Game {
        var game = new Game();
        game.patience = 0;
        game.play(board(seeds, turn), true);
        return game;
    }

    function total(b as Board) as Number {
        var sum = b.hand;
        for (var i = 0; i < Board.PLACES; i++) {
            sum += b.seeds[i];
        }
        return sum;
    }

    // Presses anything at random and draws every screen it leads to. No seed may get lost.
    function mash(logger as Logger, seed as Number) as Boolean {
        var dc = screen();
        var game = new Game();
        var view = new GameView(game);
        view.onLayout(dc);
        game.patience = 0;
        Math.srand(seed); // after the game, which seeds it with the time
        var buttons = [:start, :up, :down, :start, :back, :menu] as Array<Symbol>;
        var modes = 0;
        var moves = 0;
        for (var i = 0; i < 60; i++) {
            if (i % 20 == 0) {
                game.level = i / 20 * 2;
                game.play(board([1, 0, 2, 5, 3, 1, 13, 2, 0, 4, 1, 0, 1, 15] as Array<Number>, i == 0 ? 1 : 0), i == 20);
                game.seen = i == 40 ? 0 : 15;
            }
            var button = buttons[Math.rand() % (Math.rand() % 3 == 0 ? 6 : 3)];
            if (game.mode == MODE_MENU && button == :back) {
                button = :down;
            } else if (game.mode == MODE_PAUSE && button == :start && game.selected == 3) {
                button = :up; // not "Leave": that ends the test
            }
            game.press(button);
            if (Math.rand() % 3 == 0) {
                view.onUpdate(dc);
            } else if (Math.rand() % 3 == 0 && game.mode != MODE_PAUSE) {
                view.tap(Math.rand() % 120, Math.rand() % 120);
            } else {
                game.onFrame();
            }
            modes |= 1 << (game.mode as Number);
            moves |= 1 << (game.movement as Number);
            if (total(game.board as Board) != 48) {
                logger.error(("press " + i + ": " + total(game.board as Board) + " seeds") as String);
                return false;
            }
        }
        game.stopTimer();
        logger.debug("screens seen: " + modes + ", movements: " + moves);
        return true;
    }
}

(:test)
function firstMove(logger as Logger) as Boolean {
    var game = Checks.started(new Board(0).seeds, 0);
    var b = game.board as Board;
    Test.assertEqual(game.chosen, 2);
    Test.assertEqual(b.landing(2), 6); // the last seed falls into the own store
    game.press(:start);
    Test.assertEqual(game.movement, MOVE_SOW);
    Test.assertEqual(b.hand, 4);
    game.press(:down); // only ends the movement
    Test.assertEqual(game.movement, MOVE_AGAIN);
    Test.assertEqual(b.seeds[6], 1);
    Test.assertEqual(b.turn, 0);
    Test.assertEqual(game.chosen, 3); // 2 is empty, and the rings show the next one already
    game.press(:down); // counts: the turn is on
    Test.assertEqual(game.movement, MOVE_NONE);
    Test.assertEqual(game.chosen, 4);
    game.stopTimer();
    return true;
}

(:test)
function catchesAcross(logger as Logger) as Boolean {
    // One seed from 1 falls into the empty 2, across from 10 with 5 seeds.
    var game = Checks.started([0, 1, 0, 0, 3, 0, 20, 0, 0, 0, 5, 0, 0, 19] as Array<Number>, 0);
    var b = game.board as Board;
    game.sow(1);
    game.skip();
    Test.assertEqual(game.movement, MOVE_TAKE);
    Test.assertEqual(game.caught, 6);
    game.skip();
    Test.assertEqual(b.seeds[6], 26);
    Test.assertEqual(b.seeds[2] + b.seeds[10], 0);
    Test.assertEqual(game.movement, MOVE_SWEEP); // the upper side has nothing left
    game.skip();
    Test.assertEqual(game.movement, MOVE_END);
    Test.assertEqual(b.seeds[6], 29);
    game.skip();
    Test.assertEqual(game.mode, MODE_OVER);
    game.stopTimer();
    return true;
}

// What the rings and the middle say about a pit is what happens.
(:test)
function foretellsCatches(logger as Logger) as Boolean {
    Math.srand(5);
    var catches = 0;
    for (var i = 0; i < 24; i++) {
        var seeds = [] as Array<Number>;
        for (var k = 0; k < Board.PLACES; k++) {
            seeds.add(Math.rand() % 3 == 0 ? 0 : Math.rand() % (i < 12 ? 5 : 15));
        }
        var b = Checks.board(seeds, i % 2);
        for (var k = 0; k < 6; k++) {
            var pit = b.turn * 7 + k;
            var after = Board.unpack(b.pack());
            var place = b.landing(pit);
            if (seeds[pit] > 0) {
                after.lift(pit);
                while (after.hand > 0) {
                    after.drop();
                }
                Test.assertEqual(after.at, place);
                Test.assertEqual(b.bounty(pit), after.caught());
                catches += after.caught() > 0 ? 1 : 0;
            } else {
                Test.assertEqual(b.prey(pit), -1);
            }
        }
    }
    logger.debug("catches: " + catches);
    return catches > 9;
}

(:test)
function noCatchWithoutSeedsAcross(logger as Logger) as Boolean {
    var b = Checks.board([0, 1, 0, 0, 3, 0, 20, 4, 0, 0, 0, 1, 0, 19] as Array<Number>, 0);
    b.lift(1);
    b.drop();
    Test.assertEqual(b.caught(), 0);
    b.take();
    Test.assertEqual(b.seeds[2], 1);
    Test.assert(!b.pass());
    Test.assertEqual(b.turn, 1);
    return true;
}

(:test)
function skipsTheOtherStore(logger as Logger) as Boolean {
    var b = Checks.board([0, 0, 0, 0, 0, 9, 10, 4, 4, 4, 4, 4, 4, 5] as Array<Number>, 0);
    Test.assertEqual(b.landing(5), 1);
    Test.assertEqual(b.after(12), 0);
    b.turn = 1;
    Test.assertEqual(b.after(5), 7);
    Test.assertEqual(b.after(12), 13);
    return true;
}

(:test)
function buttonsSkipEmptyPits(logger as Logger) as Boolean {
    var game = Checks.started([2, 0, 1, 0, 0, 3, 10, 1, 0, 0, 2, 0, 3, 26] as Array<Number>, 0);
    Test.assertEqual(game.chosen, 2);
    game.press(:down);
    Test.assertEqual(game.chosen, 5);
    game.press(:down);
    Test.assertEqual(game.chosen, 0);
    game.press(:up);
    Test.assertEqual(game.chosen, 5);
    game.stopTimer();
    // The upper side's pits run the other way: Down still goes to the right.
    game = Checks.started([2, 0, 1, 0, 0, 3, 10, 1, 0, 0, 2, 0, 3, 26] as Array<Number>, 1);
    Test.assertEqual(game.chosen, 7);
    game.press(:up);
    Test.assertEqual(game.chosen, 10);
    game.press(:up);
    Test.assertEqual(game.chosen, 12);
    game.press(:down);
    Test.assertEqual(game.chosen, 10);
    game.stopTimer();
    return true;
}

(:test)
function tapTwiceToSow(logger as Logger) as Boolean {
    var game = Checks.started(new Board(0).seeds, 0);
    game.touch(4);
    Test.assertEqual(game.chosen, 4);
    Test.assertEqual(game.movement, MOVE_NONE);
    game.touch(8); // not this side's
    game.touch(-1);
    game.touch(6);
    Test.assertEqual(game.chosen, 4);
    game.touch(4);
    Test.assertEqual(game.movement, MOVE_SOW);
    game.stopTimer();
    // Also the pit that is chosen from the start. Up and Down take the first tap back.
    game = Checks.started(new Board(0).seeds, 0);
    game.touch(2);
    Test.assertEqual(game.movement, MOVE_NONE);
    game.press(:down);
    game.press(:up);
    game.touch(2);
    Test.assertEqual(game.movement, MOVE_NONE);
    game.touch(2);
    Test.assertEqual(game.movement, MOVE_SOW);
    game.stopTimer();
    return true;
}

(:test)
function startAgainAsks(logger as Logger) as Boolean {
    var game = new Game();
    game.patience = 0;
    game.level = 8;
    game.row = 3;
    game.play(new Board(0), false);
    game.press(:back);
    game.choose(1); // nothing played yet: no question
    Test.assertEqual(game.mode, MODE_PLAY);
    Test.assertEqual(game.row, 3);
    game.sow(0);
    game.press(:back);
    game.press(:down);
    game.press(:start);
    Test.assert(game.asked && game.mode == MODE_PAUSE);
    game.press(:down); // no
    Test.assert(!game.asked);
    game.choose(1);
    game.choose(1); // yes
    Test.assertEqual(game.mode, MODE_PLAY);
    Test.assert((game.board as Board).untouched());
    Test.assertEqual(game.row, 0); // giving up isn't winning
    game.stopTimer();
    return true;
}

(:test)
function rulesWaitForAReader(logger as Logger) as Boolean {
    var game = new Game();
    game.play(new Board(0), true);
    game.seen = 1;
    game.sow(2);
    game.press(:start); // to the last seed: an extra turn, for the first time
    Test.assertEqual(game.movement, MOVE_TIP);
    Test.assertEqual(game.page, 1);
    game.press(:start); // meant for the seeds
    Test.assertEqual(game.movement, MOVE_TIP);
    Test.assertEqual(game.seen, 1);
    game.stopTimer();
    game = Checks.started(new Board(0).seeds, 0);
    game.seen = 1;
    game.sow(2);
    game.press(:start);
    game.press(:start);
    Test.assert(game.movement != MOVE_TIP);
    Test.assertEqual(game.seen, 3);
    game.stopTimer();
    return true;
}

(:test)
function brokenStorageIsLeftAside(logger as Logger) as Boolean {
    var keys = ["kept", "alone", "two"] as Array<String>;
    var was = [] as Array;
    for (var i = 0; i < 3; i++) {
        was.add(Application.Storage.getValue(keys[i]));
    }
    var bad = [5, "x", [1, 2], [4, 0, 15, 0, 0]] as Array<Application.Storage.ValueType>;
    for (var i = 0; i < bad.size(); i++) {
        for (var k = 0; k < 3; k++) {
            Application.Storage.setValue(keys[k], k == 0 ? bad[i] : bad[i % 3]);
        }
        var game = new Game();
        Test.assertEqual(game.mode, MODE_MENU);
        Test.assertEqual(game.level, i == 3 ? 4 : 0);
    }
    for (var i = 0; i < 3; i++) {
        if (was[i] == null) {
            Application.Storage.deleteValue(keys[i]);
        } else {
            Application.Storage.setValue(keys[i], was[i] as Application.Storage.ValueType);
        }
    }
    return true;
}

(:test)
function pauseEndsTheMove(logger as Logger) as Boolean {
    var game = Checks.started(new Board(0).seeds, 0);
    game.sow(0);
    game.press(:back);
    Test.assertEqual(game.mode, MODE_PAUSE);
    var b = game.board as Board;
    Test.assertEqual(b.hand, 0);
    Test.assertEqual(b.seeds[4], 5);
    Test.assertEqual(b.turn, 1);
    game.press(:back);
    Test.assertEqual(game.mode, MODE_PLAY);
    Test.assert(game.mayChoose());
    Test.assertEqual(game.chosen, 9);
    game.stopTimer();
    return true;
}

(:test)
function watchThinksAndPlays(logger as Logger) as Boolean {
    var game = new Game();
    game.level = 6;
    game.play(new Board(1), false);
    Test.assertEqual(game.movement, MOVE_THINK);
    Test.assert(!game.mayChoose());
    game.press(:start); // can't play for the watch
    game.touch(2);
    Test.assertEqual(game.movement, MOVE_THINK);
    game.press(:back);
    Test.assertEqual(game.mode, MODE_PAUSE);
    game.press(:start); // go on
    Test.assertEqual(game.movement, MOVE_THINK);
    game.stopTimer();
    return true;
}

(:test)
function winningClimbs(logger as Logger) as Boolean {
    var game = new Game();
    game.patience = 0;
    game.level = 2;
    var end = [0, 0, 0, 0, 0, 1, 25, 0, 0, 0, 0, 2, 0, 20] as Array<Number>;
    game.play(Checks.board(end, 0), false);
    for (var i = 0; i < 9 && game.mode == MODE_PLAY; i++) {
        game.press(:start);
    }
    Test.assertEqual(game.mode, MODE_OVER);
    Test.assert(game.climbed);
    Test.assertEqual(game.level, 3);
    // On the last level wins are counted.
    game.level = 8;
    game.row = 1;
    game.play(Checks.board(end, 0), false);
    for (var i = 0; i < 9 && game.mode == MODE_PLAY; i++) {
        game.press(:start);
    }
    Test.assert(game.champion && !game.climbed);
    Test.assertEqual(game.row, 2);
    Test.assertEqual(game.level, 8);
    // A draw ends the row, too.
    game.play(Checks.board([0, 0, 0, 0, 0, 1, 23, 0, 0, 0, 0, 2, 0, 22] as Array<Number>, 0), false);
    for (var i = 0; i < 9 && game.mode == MODE_PLAY; i++) {
        game.press(:start);
    }
    Test.assertEqual((game.board as Board).lead(), 0);
    Test.assertEqual(game.row, 0);
    game.row = 4;
    // A loss changes nothing but the count.
    game.play(Checks.board([0, 0, 0, 0, 0, 1, 10, 0, 0, 0, 0, 2, 0, 35] as Array<Number>, 0), false);
    for (var i = 0; i < 9 && game.mode == MODE_PLAY; i++) {
        game.press(:start);
    }
    Test.assert(!game.champion && !game.climbed);
    Test.assertEqual(game.row, 0);
    Test.assertEqual(game.level, 8);
    game.stopTimer();
    return true;
}

(:test)
function keptGameGoesOn(logger as Logger) as Boolean {
    var a = new Board(0);
    a.lift(0);
    while (a.hand > 0) {
        a.drop();
    }
    a.pass();
    var b = Board.unpack(a.pack());
    Test.assertEqual(b.turn, 1);
    Test.assertEqual(a.seeds.toString(), b.seeds.toString());
    b.lift(8);
    Test.assertEqual(a.seeds[8], 4); // two boards, not one
    return true;
}

(:test)
function slipsPlayAnything(logger as Logger) as Boolean {
    var b = new Board(0);
    var seen = 0;
    for (var i = 0; i < 40; i++) {
        var rival = new Rival(b, 1, 100);
        Test.assert(rival.choice >= 0 && rival.choice < 6);
        seen |= 1 << rival.choice;
    }
    Test.assert(seen > 20);
    // Only one move: no need to think.
    Test.assertEqual(new Rival(Checks.board([0, 0, 0, 2, 0, 0, 9, 1, 1, 1, 1, 1, 1, 9] as Array<Number>, 0), 5, 0).choice, 3);
    return true;
}

(:test)
function tapsFindTheirPlace(logger as Logger) as Boolean {
    var view = new GameView(new Game());
    view.onLayout(Checks.screen());
    view.layOut(400);
    for (var i = 0; i < Board.PLACES; i++) {
        for (var off = -10; off <= 10; off += 10) {
            var a = Math.toRadians((i - 6) * 360.0 / 14 + off);
            Test.assertEqual(view.placeAt((200 + 160 * Math.cos(a)).toNumber(), (200 - 160 * Math.sin(a)).toNumber()), i);
        }
    }
    Test.assertEqual(view.placeAt(203, 198), -1);
    return true;
}

(:test)
function textsFitTheMiddle(logger as Logger) as Boolean {
    var dc = Checks.screen();
    var view = new GameView(new Game());
    view.onLayout(dc);
    view.layOut(System.getDeviceSettings().screenWidth);
    var room = view.middleRoom(dc);
    logger.debug("widest text: " + room[0] + " of " + room[1] + " px");
    return room[0] <= room[1];
}

(:test)
function anyPress0(logger as Logger) as Boolean {
    return Checks.mash(logger, 1);
}

(:test)
function anyPress1(logger as Logger) as Boolean {
    return Checks.mash(logger, 2);
}

(:test)
function anyPress2(logger as Logger) as Boolean {
    return Checks.mash(logger, 3);
}

(:test)
function anyPress3(logger as Logger) as Boolean {
    return Checks.mash(logger, 4);
}

(:test)
function anyPress4(logger as Logger) as Boolean {
    return Checks.mash(logger, 5);
}

(:test)
function anyPress5(logger as Logger) as Boolean {
    return Checks.mash(logger, 6);
}

(:test)
function replay00(logger as Logger) as Boolean {
    return Replay.run(logger, 0);
}

(:test)
function replay01(logger as Logger) as Boolean {
    return Replay.run(logger, 1);
}

(:test)
function replay02(logger as Logger) as Boolean {
    return Replay.run(logger, 2);
}

(:test)
function replay03(logger as Logger) as Boolean {
    return Replay.run(logger, 3);
}

(:test)
function replay04(logger as Logger) as Boolean {
    return Replay.run(logger, 4);
}

(:test)
function replay05(logger as Logger) as Boolean {
    return Replay.run(logger, 5);
}

(:test)
function replay06(logger as Logger) as Boolean {
    return Replay.run(logger, 6);
}

(:test)
function replay07(logger as Logger) as Boolean {
    return Replay.run(logger, 7);
}

(:test)
function replay08(logger as Logger) as Boolean {
    return Replay.run(logger, 8);
}

(:test)
function replay09(logger as Logger) as Boolean {
    return Replay.run(logger, 9);
}

(:test)
function replay10(logger as Logger) as Boolean {
    return Replay.run(logger, 10);
}

(:test)
function replay11(logger as Logger) as Boolean {
    return Replay.run(logger, 11);
}

(:test)
function replay12(logger as Logger) as Boolean {
    return Replay.run(logger, 12);
}

(:test)
function replay13(logger as Logger) as Boolean {
    return Replay.run(logger, 13);
}

(:test)
function replay14(logger as Logger) as Boolean {
    return Replay.run(logger, 14);
}

(:test)
function replay15(logger as Logger) as Boolean {
    return Replay.run(logger, 15);
}

(:test)
function replay16(logger as Logger) as Boolean {
    return Replay.run(logger, 16);
}

(:test)
function replay17(logger as Logger) as Boolean {
    return Replay.run(logger, 17);
}

(:test)
function replay18(logger as Logger) as Boolean {
    return Replay.run(logger, 18);
}

(:test)
function replay19(logger as Logger) as Boolean {
    return Replay.run(logger, 19);
}

(:test)
function replay20(logger as Logger) as Boolean {
    return Replay.run(logger, 20);
}

(:test)
function replay21(logger as Logger) as Boolean {
    return Replay.run(logger, 21);
}

(:test)
function replay22(logger as Logger) as Boolean {
    return Replay.run(logger, 22);
}

(:test)
function replay23(logger as Logger) as Boolean {
    return Replay.run(logger, 23);
}

(:test)
function think00(logger as Logger) as Boolean {
    return Replay.think(logger, 0);
}

(:test)
function think01(logger as Logger) as Boolean {
    return Replay.think(logger, 1);
}

(:test)
function think02(logger as Logger) as Boolean {
    return Replay.think(logger, 2);
}

(:test)
function think03(logger as Logger) as Boolean {
    return Replay.think(logger, 3);
}

(:test)
function think04(logger as Logger) as Boolean {
    return Replay.think(logger, 4);
}

(:test)
function think05(logger as Logger) as Boolean {
    return Replay.think(logger, 5);
}

(:test)
function think06(logger as Logger) as Boolean {
    return Replay.think(logger, 6);
}

(:test)
function think07(logger as Logger) as Boolean {
    return Replay.think(logger, 7);
}

(:test)
function think08(logger as Logger) as Boolean {
    return Replay.think(logger, 8);
}

(:test)
function think09(logger as Logger) as Boolean {
    return Replay.think(logger, 9);
}

(:test)
function think10(logger as Logger) as Boolean {
    return Replay.think(logger, 10);
}

(:test)
function think11(logger as Logger) as Boolean {
    return Replay.think(logger, 11);
}

(:test)
function think12(logger as Logger) as Boolean {
    return Replay.think(logger, 12);
}

(:test)
function think13(logger as Logger) as Boolean {
    return Replay.think(logger, 13);
}

(:test)
function think14(logger as Logger) as Boolean {
    return Replay.think(logger, 14);
}

(:test)
function think15(logger as Logger) as Boolean {
    return Replay.think(logger, 15);
}

(:test)
function think16(logger as Logger) as Boolean {
    return Replay.think(logger, 16);
}

(:test)
function think17(logger as Logger) as Boolean {
    return Replay.think(logger, 17);
}

(:test)
function think18(logger as Logger) as Boolean {
    return Replay.think(logger, 18);
}

(:test)
function think19(logger as Logger) as Boolean {
    return Replay.think(logger, 19);
}

(:test)
function think20(logger as Logger) as Boolean {
    return Replay.think(logger, 20);
}

(:test)
function think21(logger as Logger) as Boolean {
    return Replay.think(logger, 21);
}

(:test)
function think22(logger as Logger) as Boolean {
    return Replay.think(logger, 22);
}

(:test)
function think23(logger as Logger) as Boolean {
    return Replay.think(logger, 23);
}

(:test)
function think24(logger as Logger) as Boolean {
    return Replay.think(logger, 24);
}

(:test)
function think25(logger as Logger) as Boolean {
    return Replay.think(logger, 25);
}

(:test)
function think26(logger as Logger) as Boolean {
    return Replay.think(logger, 26);
}

(:test)
function think27(logger as Logger) as Boolean {
    return Replay.think(logger, 27);
}

(:test)
function think28(logger as Logger) as Boolean {
    return Replay.think(logger, 28);
}

(:test)
function think29(logger as Logger) as Boolean {
    return Replay.think(logger, 29);
}
