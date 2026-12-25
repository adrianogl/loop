import Toybox.Graphics;
import Toybox.Lang;

module Fonts {
    const SMALL = 26;
    const CAPTION = 26;
    const TOTAL = 30;
    const NEXT = 34;
    const BLOCK = 40;
    const LEFT_OVER = 72;
    const FOCUS = 78;
    const FIT_STEP = 6;
    const TITLE = 42;
    const BODY = 30;
    const ADJUST = 66;
    const BOLD_FACES = ["RobotoCondensedBold", "RobotoRegular"];
    const REGULAR_FACES = ["RobotoCondensedRegular", "RobotoRegular"];

    var _cache = {};

    function font(size) {
        return load(size, true);
    }

    function regular(size) {
        return load(size, false);
    }

    function load(size, bold) {
        var key = bold ? size : -size;
        var cached = _cache[key];
        if (cached != null) {
            return cached;
        }
        var loaded = null;
        if (Graphics has :getVectorFont) {
            loaded = Graphics.getVectorFont({ :face => bold ? BOLD_FACES : REGULAR_FACES, :size => size });
        }
        if (loaded == null) {
            loaded = fallback(size);
        }
        _cache[key] = loaded;
        return loaded;
    }

    function fallback(size) {
        if (size >= ADJUST) {
            return Graphics.FONT_NUMBER_MILD;
        }
        if (size >= TITLE) {
            return Graphics.FONT_MEDIUM;
        }
        if (size >= BODY) {
            return Graphics.FONT_SMALL;
        }
        if (size >= SMALL) {
            return Graphics.FONT_TINY;
        }
        return Graphics.FONT_XTINY;
    }
}
