import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;

module Screens {
    function draw(dc, session, flags) {
        dc.setColor(Palette.BG, Palette.BG);
        dc.clear();
        if (!isFull(dc, flags)) {
            compact(dc, session);
            return;
        }
        var screen = session.screen();
        if (screen == Screen.DONE) {
            summary(dc, session);
            return;
        }
        focus(dc, session, screen);
    }

    function isFull(dc, flags) {
        var screenHeight = System.getDeviceSettings().screenHeight;
        return (flags & Obscure.ALL) == Obscure.ALL && dc.getHeight() >= screenHeight * Layout.FULL_FRACTION;
    }

    function compact(dc, session) {
        var font = Fonts.font(Fonts.SMALL);
        var value = Draw.clip(dc, font, Texts.compact(session), dc.getWidth() - 2 * Layout.SIDE);
        Draw.text(dc, dc.getWidth() / 2, dc.getHeight() / 2, font, Palette.LIME, value);
    }

    function focus(dc, session, screen) {
        var s = dc.getHeight() / Layout.BASE;
        var cx = dc.getWidth() / 2;
        var planned = screen == Screen.PLAN || screen == Screen.WAITING;
        if (planned) {
            Draw.ring(dc, session.workoutProgress(), Layout.RING_W * s, Layout.RING_INSET * s);
            Draw.text(dc, cx, Layout.TOTAL_Y * s, Fonts.font(Fonts.TOTAL), Palette.DIM, Texts.total(session));
        }
        var title = Fonts.font(Fonts.BLOCK);
        Draw.text(dc, cx, Layout.NAME_Y * s, title, Palette.LIME, Draw.clip(dc, title, Texts.currentName(session), Layout.NAME_W * s));
        Draw.text(dc, cx, Layout.TARGET_Y * s, title, Palette.TXT, Texts.currentTarget(session));
        if (screen == Screen.WAITING) {
            Draw.text(dc, cx, Layout.VALUE_Y * s, title, Palette.SOFT, Texts.gps(session));
        } else {
            column(dc, s, Layout.LEFT_X, Fonts.FOCUS, Texts.leftColumn(session), leftColor(session));
            column(dc, s, Layout.RIGHT_X, Fonts.LEFT_OVER, Texts.rightColumn(session), Palette.TXT);
            progressBar(dc, session, screen, s);
        }
        var next = Texts.next(session);
        for (var i = 0; i < next.size(); i++) {
            var font = Fonts.font(Fonts.NEXT);
            var width = (i == 0 ? Layout.NEXT_W : Layout.LAST_W) * s;
            Draw.text(dc, cx, (Layout.NEXT_Y + i * Layout.NEXT_STEP) * s, font, i == 0 ? Palette.SOFT : Palette.DIM, Draw.clip(dc, font, next[i], width));
        }
    }

    function column(dc, s, x, largest, content, color) {
        Draw.text(dc, x * s, Layout.CAPTION_Y * s, Fonts.regular(Fonts.CAPTION), Palette.DIM, content[0]);
        var font = Draw.fit(dc, largest, content[1], Layout.COLUMN_W * s);
        Draw.text(dc, x * s, Layout.VALUE_Y * s, font, color, Draw.clip(dc, font, content[1], Layout.COLUMN_MAX_W * s));
    }

    function leftColor(session) {
        if (session.restsInSeries()) {
            return Palette.REST;
        }
        var state = Pace.state(session.shownPace(), session.currentBand(), 0);
        if (state == BandState.OK) {
            return Palette.LIME;
        }
        return state == BandState.WAIT ? Palette.TXT : Palette.YELLOW;
    }

    function progressBar(dc, session, screen, s) {
        var x = Layout.BAR_X * s;
        var y = Layout.BAR_Y * s;
        var w = dc.getWidth() - 2 * x;
        var h = Layout.BAR_H * s;
        if (screen != Screen.PLAN) {
            if (session.remaining() != null) {
                Draw.bar(dc, x, y, w, h, session.stepProgress());
            }
            return;
        }
        var block = session.currentBlock();
        if (session.plan.block(block)[BlockPos.KIND] != BlockKind.SERIES) {
            Draw.bar(dc, x, y, w, h, session.blockProgress());
            return;
        }
        var results = session.repResults(block);
        var gap = (results.size() > Layout.SEG_TIGHT_FROM ? Layout.SEG_GAP_TIGHT : Layout.SEG_GAP) * s;
        Draw.segments(dc, x, y, w, h, results, session.stepProgress(), gap);
    }

    function summary(dc, session) {
        var s = dc.getHeight() / Layout.BASE;
        var cx = dc.getWidth() / 2;
        var plan = session.plan;
        Draw.ring(dc, 1.0, Layout.RING_W * s, Layout.RING_INSET * s);
        Draw.text(dc, cx, Layout.DONE_TITLE_Y * s, Fonts.font(Fonts.NEXT), Palette.LIME, Words.DONE);
        var range = plan.page((System.getTimer() / Layout.PAGE_MS) % plan.pageCount());
        for (var i = range[0]; i < range[1]; i++) {
            row(dc, s, (Layout.DONE_ROW_Y + (i - range[0]) * Layout.DONE_ROW_STEP) * s, plan.block(i)[BlockPos.NAME], Texts.donePace(session, i));
        }
        Draw.text(dc, cx, Layout.DONE_FOOTER_Y * s, Fonts.font(Fonts.NEXT), Palette.TXT, Texts.result(session));
    }

    function row(dc, s, cy, name, value) {
        var font = Fonts.regular(Fonts.NEXT);
        var x0 = Layout.DONE_ROW_X * s;
        var x1 = dc.getWidth() - x0;
        var nameX = x0 + (Layout.CHECK_W + Layout.CHECK_GAP) * s;
        Draw.check(dc, x0, cy, Layout.CHECK_W * s, Palette.DIM);
        var room = x1 - nameX - Draw.width(dc, font, value) - Layout.NAME_GAP * s;
        Draw.left(dc, nameX, cy, font, Palette.SOFT, Draw.clip(dc, font, name, room));
        Draw.right(dc, x1, cy, font, Palette.TXT, value);
    }
}
