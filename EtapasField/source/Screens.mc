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
        if (screen == Screen.NO_PLAN || screen == Screen.FREE) {
            lone(dc, session, screen);
            return;
        }
        list(dc, session, screen);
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

    function lone(dc, session, screen) {
        var s = dc.getHeight() / Layout.BASE;
        var withBar = screen == Screen.NO_PLAN && session.remaining() != null;
        var top = (dc.getHeight() - cardHeight(s, withBar)) / 2;
        card(dc, session, s, top, withBar ? session.stepProgress() : null, null);
    }

    function list(dc, session, screen) {
        var s = dc.getHeight() / Layout.BASE;
        var cx = dc.getWidth() / 2;
        var gap = Layout.GAP * s;
        var y = Layout.TOP * s;
        var header = Fonts.font(Fonts.LABEL);
        Draw.text(dc, cx, y + Layout.HEADER_H * s / 2, header, Palette.DIM, Draw.clip(dc, header, Texts.header(session), dc.getWidth() - 2 * (Layout.SIDE + Layout.ROW_INSET) * s));
        y += Layout.HEADER_H * s + gap;
        var plan = session.plan;
        var done = screen == Screen.DONE;
        var current = session.currentBlock();
        var range = done ? plan.page((System.getTimer() / Layout.PAGE_MS) % plan.pageCount()) : plan.window(current);
        for (var i = range[0]; i < range[1]; i++) {
            if (done || session.blockDone(i)) {
                row(dc, s, y, Palette.GRAY, plan.block(i)[BlockPos.NAME], Texts.donePace(session, i), true);
                y += Layout.ROW_H * s + gap;
            } else if (i == current) {
                card(dc, session, s, y, null, i);
                y += cardHeight(s, true) + gap;
            } else {
                var block = plan.block(i);
                row(dc, s, y, Palette.SOFT, block[BlockPos.NAME], Texts.blockTarget(block), false);
                y += Layout.ROW_H * s + gap;
            }
        }
        Draw.text(dc, cx, y + Layout.HEADER_H * s / 2, Fonts.regular(Fonts.LABEL), Palette.DIM, Texts.footer(session));
    }

    function row(dc, s, y, color, name, value, done) {
        var font = Fonts.regular(Fonts.SMALL);
        var x0 = (Layout.SIDE + Layout.ROW_INSET) * s;
        var x1 = dc.getWidth() - x0;
        var cy = y + Layout.ROW_H * s / 2;
        var nameX = x0;
        if (done) {
            Draw.check(dc, x0, cy, Layout.CHECK_W * s, color);
            nameX += (Layout.CHECK_W + Layout.CHECK_GAP) * s;
        }
        line(dc, font, color, nameX, x1, cy, name, value, s);
    }

    function line(dc, font, color, x0, x1, cy, name, value, s) {
        var room = x1 - x0 - Draw.width(dc, font, value) - (value == null ? 0 : Layout.NAME_GAP * s);
        Draw.left(dc, x0, cy, font, color, Draw.clip(dc, font, name, room));
        Draw.right(dc, x1, cy, font, color, value);
    }

    function cardHeight(s, withBar) {
        var height = 2 * Layout.CARD_PAD_Y + Layout.ROW_H + Layout.CARD_GAP + Layout.DETAIL_H;
        if (withBar) {
            height += Layout.BAR_H + Layout.CARD_GAP;
        }
        return height * s;
    }

    function card(dc, session, s, top, progress, blockIndex) {
        var withBar = blockIndex != null || progress != null;
        var x = Layout.SIDE * s;
        var w = dc.getWidth() - 2 * x;
        dc.setColor(Palette.LIME_BG, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, top, w, cardHeight(s, withBar), Layout.CARD_RADIUS * s);
        var x0 = x + Layout.CARD_PAD_X * s;
        var x1 = x + w - Layout.CARD_PAD_X * s;
        var y = top + Layout.CARD_PAD_Y * s;
        line(dc, Fonts.font(Fonts.SMALL), Palette.LIME, x0, x1, y + Layout.ROW_H * s / 2, Texts.currentName(session), Texts.currentTarget(session), s);
        y += (Layout.ROW_H + Layout.CARD_GAP) * s;
        if (withBar) {
            progressBar(dc, session, x0, y, x1 - x0, Layout.BAR_H * s, progress, blockIndex, s);
            y += (Layout.BAR_H + Layout.CARD_GAP) * s;
        }
        line(dc, Fonts.regular(Fonts.LABEL), Palette.TXT, x0, x1, y + Layout.DETAIL_H * s / 2, Texts.detail(session), Texts.currentPace(session), s);
    }

    function progressBar(dc, session, x, y, w, h, progress, blockIndex, s) {
        if (blockIndex == null) {
            Draw.bar(dc, x, y, w, h, progress);
            return;
        }
        if (session.plan.block(blockIndex)[BlockPos.KIND] != BlockKind.SERIES) {
            Draw.bar(dc, x, y, w, h, session.blockProgress());
            return;
        }
        var results = session.repResults(blockIndex);
        var gap = (results.size() > Layout.SEG_TIGHT_FROM ? Layout.SEG_GAP_TIGHT : Layout.SEG_GAP) * s;
        Draw.segments(dc, x, y, w, h, results, session.stepProgress(), gap);
    }
}
