import Toybox.Lang;

// The colours, in three sets: AMOLED screens (360 pixels and up) show dark tones; the MIP screens of other round watches have
// 64 colours, where dark tones would turn black; the Forerunner 55 (208 pixels) has only 8.
class Look {

    var amoled as Boolean;
    var few as Boolean; // 8 colours
    var text as Number;
    var soft as Number;
    var dim as Number;
    var gold as Number;
    var red as Number;
    var green as Number;
    var row as Number; // behind the chosen row
    var button as Number;
    var sides as Array<Number>; // the stores of the lower and the upper side
    var rims as Array<Number>; // round their pits
    var bowls as Array<Number>; // their pits

    private const AMOLED_SEEDS = [0xFF6B6B, 0xFFD166, 0x4ECDC4, 0xC38BFF, 0x8FE36B, 0xFF9F5A, 0x7FB2FF] as Array<Number>;
    private const MIP_SEEDS = [0xFF5555, 0xFFFF55, 0x55FFFF, 0xFFAAFF, 0x55FF55, 0xFFAA55, 0xAAAAFF] as Array<Number>;
    private const FEW_SEEDS = [0xFF0000, 0xFFFFFF, 0x00FF00, 0xFF00FF, 0xFFFF00] as Array<Number>;

    function initialize(width as Number) {
        amoled = width >= 360;
        few = width == 208;
        text = 0xFFFFFF;
        soft = pick(0xA9B2C3, 0xAAAAAA, 0xFFFFFF);
        dim = pick(0x4A5163, 0x555555, 0x0000FF);
        gold = pick(0xFFCF33, 0xFFAA00, 0xFFFF00);
        red = pick(0xFF4B4B, 0xFF5555, 0xFF0000);
        green = pick(0x7ED957, 0x55FF55, 0x00FF00);
        row = pick(0x26304A, 0x555555, 0x0000FF);
        button = pick(0x2C6FC4, 0x0055FF, 0x0000FF);
        sides = [gold, pick(0x4FC3F7, 0x55AAFF, 0x00FFFF)] as Array<Number>;
        rims = [pick(0x7A6220, 0xAA5500, 0xFFFF00), pick(0x23607F, 0x0055AA, 0x00FFFF)] as Array<Number>;
        bowls = [pick(0x2A230F, 0x000000, 0x000000), pick(0x0F2430, 0x000000, 0x000000)] as Array<Number>;
    }

    // The colour for this watch: AMOLED, 64 colours or 8.
    function pick(rich as Number, mip as Number, eight as Number) as Number {
        return amoled ? rich : (few ? eight : mip);
    }

    function seed(i as Number) as Number {
        var colors = amoled ? AMOLED_SEEDS : (few ? FEW_SEEDS : MIP_SEEDS);
        return colors[i % colors.size()];
    }

    // Black or white, whichever is easier to read on this colour.
    function on(color as Number) as Number {
        var light = ((color >> 16) & 0xFF) * 30 + ((color >> 8) & 0xFF) * 59 + (color & 0xFF) * 11;
        return light > 14500 ? 0x000000 : 0xFFFFFF;
    }
}
