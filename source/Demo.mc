import Toybox.Lang;
import Toybox.Timer;

// ./build.sh demo: the game plays by itself, to look at it in the simulator without anyone playing. Not in real builds.
(:demo)
class Demo {

    private var _game as Game;
    private var _goal as Number = -1; // the pit it wants to sow
    private var _wait as Number = 0;
    private var _timer as Timer.Timer = new Timer.Timer();

    function initialize(game as Game) {
        _game = game;
        _game.level = 3;
        // First the end of a game, then whole ones.
        _game.play(Board.unpack([[1, 0, 2, 0, 3, 1, 17, 2, 0, 4, 1, 0, 1, 16], 0] as Array), false);
        _timer.start(method(:onTick), 450, true);
    }

    function onTick() as Void {
        if (_game.mode != MODE_PLAY) {
            _wait++;
            if (_wait > 12) {
                _wait = 0;
                _game.play(new Board(0), false);
            }
            return;
        }
        if (!_game.mayChoose()) {
            return;
        }
        var b = _game.board as Board;
        if (_goal < 0 || !b.canSow(_goal)) {
            var rival = new Rival(b, 2, 0);
            while (!rival.think(50)) {
            }
            _goal = rival.choice;
        }
        if (_game.chosen != _goal) {
            _game.press(_goal > _game.chosen ? :down : :up);
        } else {
            _goal = -1;
            _game.press(:start);
        }
    }
}
