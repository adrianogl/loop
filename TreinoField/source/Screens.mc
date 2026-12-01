import Toybox.Graphics;
import Toybox.WatchUi;

module Screens {
    function draw(dc, session, flags) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(Palette.BG, Palette.BG);
        dc.clear();
        if (h >= Layout.FULL_MIN_H) {
            full(dc, session);
        } else if (w >= Layout.HALF_MIN_W && h >= Layout.HALF_MIN_H) {
            var bottomSlot = (flags & WatchUi.DataField.OBSCURE_BOTTOM) != 0 && (flags & WatchUi.DataField.OBSCURE_TOP) == 0;
            half(dc, session, bottomSlot);
        } else {
            compact(dc, session);
        }
    }

    function segmentColor(state, kind) {
        if (state == SegmentState.DONE_OK) {
            return kind == RingKind.JOG ? Palette.GRAY : Palette.LIME;
        }
        if (state == SegmentState.DONE_OFF) {
            return kind == RingKind.JOG ? Palette.GRAY : Palette.YELLOW;
        }
        if (state == SegmentState.CURRENT) {
            return kind == RingKind.JOG ? Palette.RING_OFF : Palette.LIME_DIM;
        }
        if (state == SegmentState.NEXT_REST) {
            return Palette.REST_DIM;
        }
        return Palette.RING_OFF;
    }

    function ringModel(session) {
        var plan = session.plan;
        var size = plan.ring.size();
        var sizes = new [size];
        var colors = new [size];
        var fillIndex = -1;
        var fillColor = Palette.LIME;
        for (var r = 0; r < size; r++) {
            var kind = plan.ring[r][0];
            var state = session.segmentState(r);
            sizes[r] = plan.ring[r][1];
            colors[r] = segmentColor(state, kind);
            if (state == SegmentState.CURRENT) {
                fillIndex = r;
                fillColor = kind == RingKind.JOG ? Palette.GRAY : Palette.LIME;
            }
        }
        return [sizes, colors, fillIndex, fillIndex >= 0 ? session.segmentProgress() : 0.0, fillColor];
    }

    function ring(dc, session, screen) {
        if (screen == Screen.NO_PLAN) {
            return;
        }
        if (screen == Screen.FREE || session.plan == null) {
            Ring.full(dc, Palette.RING_OFF);
            return;
        }
        var model = ringModel(session);
        Ring.weighted(dc, model[0], model[1], model[2], model[3], model[4]);
    }

    function topColor(screen) {
        return screen == Screen.WAITING || screen == Screen.FREE ? Palette.DIM : Palette.LIME;
    }

    function full(dc, session) {
        var h = dc.getHeight();
        var cx = dc.getWidth() / 2;
        var screen = session.screen();
        ring(dc, session, screen);
        if (screen == Screen.DONE) {
            done(dc, session, cx, h);
            return;
        }
        if (session.mode() == Mode.REST) {
            rest(dc, session, cx, h);
            return;
        }
        Draw.text(dc, cx, h * Layout.LABEL_Y, Fonts.LABEL, topColor(screen), Texts.top(session));
        var big = screen == Screen.WAITING ? Format.km(session.plan.total) + Words.KM : Format.pace(session.displayPace());
        Draw.fit(dc, cx, h * Layout.BIG_Y, Fonts.BIG, Fonts.HALF, Palette.TXT, big, Layout.BIG_MAX_W);
        var band = screen == Screen.FREE ? null : session.currentBand();
        if (band != null) {
            var state = screen == Screen.WAITING ? BandState.WAIT : session.bandState();
            Draw.range(dc, cx, h * Layout.RANGE_Y, band, session.displayPace(), state, Layout.RANGE_LABEL_DY);
        } else {
            Draw.text(dc, cx, h * Layout.CAPTION_Y, Fonts.LABEL, Palette.DIM, Words.PACE);
        }
        var bottom = Texts.bottom(session);
        if (bottom != null) {
            Draw.text(dc, cx, h * Layout.BOTTOM_Y, Fonts.LABEL, bottom[1], bottom[0]);
        }
    }

    function rest(dc, session, cx, h) {
        Draw.text(dc, cx, h * Layout.LABEL_Y, Fonts.LABEL, Palette.REST, Texts.top(session));
        Draw.text(dc, cx, h * Layout.BIG_Y, Fonts.BIG, Palette.REST, Texts.restBig(session));
        Draw.heartRate(dc, cx, h * Layout.HR_Y, Fonts.BODY, session.heartRate);
        Draw.text(dc, cx, h * Layout.REST_NEXT_Y, Fonts.LABEL, Palette.SOFT, Texts.restNext(session));
        Draw.text(dc, cx, h * Layout.REST_LAST_Y, Fonts.LABEL, Palette.DIM, Texts.lastWork(session));
    }

    function done(dc, session, cx, h) {
        Draw.text(dc, cx, h * Layout.LABEL_Y, Fonts.LABEL, Palette.LIME, Texts.top(session));
        Draw.text(dc, cx, h * Layout.BIG_Y, Fonts.BIG, Palette.TXT, Format.pace(session.averagePace()));
        Draw.text(dc, cx, h * Layout.CAPTION_Y, Fonts.LABEL, Palette.DIM, Words.AVERAGE_PACE);
        Draw.text(dc, cx, h * Layout.DONE_LINE_Y, Fonts.BODY, Palette.LIME, Texts.doneLine(session));
        Draw.text(dc, cx, h * Layout.DONE_DRIFT_Y, Fonts.LABEL, Palette.DIM, Texts.doneDrift(session));
    }

    function half(dc, session, bottomSlot) {
        var h = dc.getHeight();
        var cx = dc.getWidth() / 2;
        var screen = session.screen();
        var labelY = h * (bottomSlot ? Layout.BOTTOM_HALF_LABEL_Y : Layout.HALF_LABEL_Y);
        var bigY = h * (bottomSlot ? Layout.BOTTOM_HALF_BIG_Y : Layout.HALF_BIG_Y);
        var rangeY = h * (bottomSlot ? Layout.BOTTOM_HALF_RANGE_Y : Layout.HALF_RANGE_Y);
        var mode = screen == Screen.DONE ? Mode.STEADY : session.mode();
        var color = mode == Mode.REST ? Palette.REST : Palette.TXT;
        Draw.text(dc, cx, labelY, Fonts.LABEL, mode == Mode.REST ? Palette.REST : topColor(screen), Texts.top(session));
        var big;
        if (screen == Screen.DONE) {
            big = Format.pace(session.averagePace());
        } else if (mode == Mode.REST) {
            big = Texts.restBig(session);
        } else if (screen == Screen.WAITING) {
            big = Format.km(session.plan.total) + Words.KM;
        } else {
            big = Format.pace(session.displayPace());
        }
        Draw.text(dc, cx, bigY, Fonts.HALF, color, big);
        if (screen == Screen.DONE || screen == Screen.FREE || mode == Mode.REST) {
            return;
        }
        var band = session.currentBand();
        if (band != null) {
            var state = screen == Screen.WAITING ? BandState.WAIT : session.bandState();
            Draw.range(dc, cx, rangeY, band, session.displayPace(), state, Layout.HALF_RANGE_LABEL_DY);
        }
    }

    function compact(dc, session) {
        var h = dc.getHeight();
        var cx = dc.getWidth() / 2;
        var size = h / 2;
        if (size > Fonts.HALF) {
            size = Fonts.HALF;
        }
        Draw.text(dc, cx, h * Layout.COMPACT_BIG_Y, size, Palette.TXT, Format.pace(session.displayPace()));
        var screen = session.screen();
        if (screen != Screen.PLAN && screen != Screen.NO_PLAN) {
            return;
        }
        var band = session.currentBand();
        if (band == null) {
            return;
        }
        var state = session.bandState();
        Draw.text(dc, cx, h * Layout.COMPACT_WORD_Y, Fonts.LABEL, state == BandState.OK ? Palette.LIME : Palette.YELLOW, Texts.word(state));
    }
}
