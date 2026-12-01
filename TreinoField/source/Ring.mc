import Toybox.Graphics;

module Ring {
    const WIDTH = 12;
    const INSET = 1;
    const GAP_DEGREES = 6;

    function radius(dc) {
        return dc.getWidth() / 2 - INSET - WIDTH / 2;
    }

    function arc(dc, from, to, color) {
        if (to - from < 1) {
            to = from + 1;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(dc.getWidth() / 2, dc.getHeight() / 2, radius(dc), Graphics.ARC_CLOCKWISE, 90 - from, 90 - to);
    }

    function weighted(dc, sizes, colors, fillIndex, fillFraction, fillColor) {
        var total = 0.0;
        for (var i = 0; i < sizes.size(); i++) {
            total += sizes[i];
        }
        if (total <= 0) {
            full(dc, Palette.RING_OFF);
            return;
        }
        dc.setPenWidth(WIDTH);
        var start = 0.0;
        for (var i = 0; i < sizes.size(); i++) {
            var span = sizes[i] * 360.0 / total;
            var from = start + GAP_DEGREES / 2.0;
            var to = start + span - GAP_DEGREES / 2.0;
            arc(dc, from, to, colors[i]);
            if (i == fillIndex && fillFraction > 0) {
                arc(dc, from, from + (to - from) * fillFraction, fillColor);
            }
            start += span;
        }
        dc.setPenWidth(1);
    }

    function full(dc, color) {
        dc.setPenWidth(WIDTH);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(dc.getWidth() / 2, dc.getHeight() / 2, radius(dc));
        dc.setPenWidth(1);
    }
}
