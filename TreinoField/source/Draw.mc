import Toybox.Graphics;
import Toybox.Math;

module Draw {
    function text(dc, x, y, font, color, value) {
        if (value == null) {
            return;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, Fonts.font(font), value, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function left(dc, x, y, font, color, value) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, Fonts.font(font), value, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function right(dc, x, y, font, color, value) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, Fonts.font(font), value, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function fit(dc, x, y, font, smaller, color, value, maxWidth) {
        var size = dc.getTextWidthInPixels(value, Fonts.font(font)) > maxWidth ? smaller : font;
        text(dc, x, y, size, color, value);
    }

    function fitLine(dc, x, y, font, smaller, color, value) {
        if (value == null) {
            return;
        }
        var r = dc.getWidth() / 2.0;
        var dy = y - dc.getHeight() / 2.0;
        var square = r * r - dy * dy;
        var width = square > 0 ? 2 * Math.sqrt(square) - 2 * Layout.EDGE_PAD : dc.getWidth();
        fit(dc, x, y, font, smaller, color, value, width);
    }

    function line(dc, x1, x2, y) {
        dc.setColor(Palette.LINE, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(x1, y, x2, y);
    }

    function heartRate(dc, x, y, size, hr) {
        var value = hr == null ? "--" : hr.format("%d");
        var font = Fonts.font(size);
        var width = dc.getTextWidthInPixels(value, font);
        var icon = size * 0.55;
        var gap = size * 0.25;
        var start = x - (width + icon + gap) / 2;
        heart(dc, start + icon / 2, y, icon);
        dc.setColor(Palette.HR, Graphics.COLOR_TRANSPARENT);
        dc.drawText(start + icon + gap, y, font, value, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function heart(dc, cx, cy, size) {
        var r = size / 4;
        dc.setColor(Palette.HR, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx - r, cy - r / 2, r);
        dc.fillCircle(cx + r, cy - r / 2, r);
        dc.fillPolygon([[cx - 2 * r, cy - r / 3], [cx + 2 * r, cy - r / 3], [cx, cy + 2 * r]]);
    }

    function dotFraction(band, pace) {
        var width = band[0] - band[1];
        if (width <= 0) {
            return 0.5;
        }
        var fraction = Layout.BAND_FROM + Layout.BAND_SPAN * (band[0] - pace) / width;
        return fraction < 0 ? 0.0 : (fraction > 1 ? 1.0 : fraction);
    }

    function range(dc, cx, top, band, pace, state, labelOffset, rangeW, labelFont, wordFont) {
        var x0 = cx - rangeW / 2;
        dc.setColor(Palette.RING_OFF, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x0, top + Layout.TRACK_TOP, rangeW, Layout.TRACK_H, Layout.TRACK_H / 2);
        dc.setColor(Palette.LIME_DIM, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x0 + rangeW * Layout.BAND_FROM, top + Layout.BAND_TOP, rangeW * Layout.BAND_SPAN, Layout.BAND_H, Layout.BAND_H / 2);
        var color = state == BandState.OK ? Palette.LIME : Palette.YELLOW;
        if (state != BandState.WAIT) {
            var x = x0 + rangeW * dotFraction(band, pace);
            var cy = top + Layout.RANGE_H / 2;
            dc.setColor(Palette.BG, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, cy, Layout.DOT / 2);
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, cy, Layout.DOT / 2 - Layout.DOT_BORDER);
        }
        var labelY = top + labelOffset;
        left(dc, x0, labelY, labelFont, Palette.SOFT, Format.pace(band[0]));
        right(dc, x0 + rangeW, labelY, labelFont, Palette.SOFT, Format.pace(band[1]));
        var wordColor = state == BandState.WAIT ? Palette.DIM : color;
        text(dc, cx, labelY, wordFont, wordColor, Texts.word(state));
    }
}
