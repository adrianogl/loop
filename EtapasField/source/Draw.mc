import Toybox.Graphics;
import Toybox.Lang;

module Draw {
    function text(dc, x, y, font, color, value) {
        put(dc, x, y, font, color, value, Graphics.TEXT_JUSTIFY_CENTER);
    }

    function left(dc, x, y, font, color, value) {
        put(dc, x, y, font, color, value, Graphics.TEXT_JUSTIFY_LEFT);
    }

    function right(dc, x, y, font, color, value) {
        put(dc, x, y, font, color, value, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    function put(dc, x, y, font, color, value, justify) {
        if (value == null) {
            return;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, value, justify | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function width(dc, font, value) {
        return value == null ? 0 : dc.getTextWidthInPixels(value, font);
    }

    function clip(dc, font, value, maxWidth) {
        if (value == null || width(dc, font, value) <= maxWidth) {
            return value;
        }
        var length = value.length();
        while (length > 1) {
            length -= 1;
            var cut = trimEnd(value.substring(0, length)) + Words.ELLIPSIS;
            if (width(dc, font, cut) <= maxWidth) {
                return cut;
            }
        }
        return Words.ELLIPSIS;
    }

    function trimEnd(value) {
        var end = value.length();
        while (end > 0 && value.substring(end - 1, end).equals(Words.SPACE)) {
            end -= 1;
        }
        return value.substring(0, end);
    }

    function fit(dc, largest, value, maxWidth) {
        for (var size = largest; size > Fonts.BLOCK; size -= Fonts.FIT_STEP) {
            var font = Fonts.font(size);
            if (width(dc, font, value) <= maxWidth) {
                return font;
            }
        }
        return Fonts.font(Fonts.BLOCK);
    }

    function ring(dc, fraction, pen, inset) {
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        var radius = cx - inset - pen / 2;
        dc.setPenWidth(pen);
        dc.setColor(Palette.FAINT, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, radius);
        dc.setColor(Palette.LIME, Graphics.COLOR_TRANSPARENT);
        var degrees = fraction * 360;
        if (degrees >= 360) {
            dc.drawCircle(cx, cy, radius);
        } else if (degrees >= 1) {
            dc.drawArc(cx, cy, radius, Graphics.ARC_CLOCKWISE, 90, (450 - degrees).toNumber() % 360);
        }
        dc.setPenWidth(1);
    }

    function check(dc, x, y, size, color) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Layout.CHECK_PEN);
        var knee = x + size * Layout.CHECK_KNEE;
        var bottom = y + size * Layout.CHECK_DROP;
        dc.drawLine(x, y, knee, bottom);
        dc.drawLine(knee, bottom, x + size, y - size * Layout.CHECK_RISE);
        dc.setPenWidth(1);
    }

    function pill(dc, x, y, w, h, color) {
        if (w <= 0) {
            return;
        }
        var radius = w < h ? w / 2 : h / 2;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, w, h, radius);
    }

    function bar(dc, x, y, w, h, fraction) {
        pill(dc, x, y, w, h, Palette.FAINT);
        pill(dc, x, y, w * fraction, h, Palette.TXT);
    }

    function segments(dc, x, y, w, h, results, progress, gap) {
        var count = results.size();
        if (count == 0) {
            bar(dc, x, y, w, h, progress);
            return;
        }
        var segment = (w - gap * (count - 1)) / count.toFloat();
        for (var i = 0; i < count; i++) {
            var left = x + i * (segment + gap);
            var state = results[i];
            if (state == RepState.ON_PACE) {
                pill(dc, left, y, segment, h, Palette.LIME);
            } else if (state == RepState.OFF_PACE) {
                pill(dc, left, y, segment, h, Palette.YELLOW);
            } else if (state == RepState.CURRENT) {
                bar(dc, left, y, segment, h, progress);
            } else {
                pill(dc, left, y, segment, h, Palette.FAINT);
            }
        }
    }
}
