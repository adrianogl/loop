import Toybox.Lang;

module Texts {
    function counter(rep, reps) {
        if (rep == null || rep <= 0) {
            return "";
        }
        if (reps == null || reps <= 0) {
            return " " + rep.format("%d");
        }
        return " " + rep.format("%d") + "/" + reps.format("%d");
    }

    function length(step) {
        if (step[StepPos.METERS] > 0) {
            return Format.distance(step[StepPos.METERS]);
        }
        if (step[StepPos.SECONDS] > 0) {
            return Format.clock(step[StepPos.SECONDS]);
        }
        return "";
    }

    function terrainName(terrain) {
        if (terrain == Terrain.UP) {
            return Words.UP;
        }
        if (terrain == Terrain.DOWN) {
            return Words.DOWN;
        }
        return terrain == Terrain.FLAT ? Words.FLAT : null;
    }

    function isClimb(step) {
        var terrain = step[StepPos.TERRAIN];
        return step[StepPos.KIND] == StepKind.STEADY && (terrain == Terrain.UP || terrain == Terrain.DOWN);
    }

    function blockLabel(plan, index) {
        var step = plan.steps[index];
        if (step[StepPos.KIND] != StepKind.STEADY) {
            return null;
        }
        if (step[StepPos.REPS] > 0) {
            return Words.BLOCK + counter(step[StepPos.REP], step[StepPos.REPS]);
        }
        if (plan.blockCount > 1 && plan.blocks[index] != null) {
            return Words.BLOCK + counter(plan.blocks[index], plan.blockCount);
        }
        return null;
    }

    function stepName(plan, index) {
        var step = plan.steps[index];
        var kind = step[StepPos.KIND];
        if (kind == StepKind.WARMUP) {
            return Words.WARMUP;
        }
        if (kind == StepKind.COOLDOWN) {
            return Words.COOLDOWN;
        }
        if (kind == StepKind.WORK) {
            return Words.WORK;
        }
        if (kind == StepKind.STRIDE) {
            return Words.STRIDE;
        }
        if (kind == StepKind.REST) {
            return step[StepPos.METERS] > 0 ? Words.JOG : Words.REST;
        }
        if (isClimb(step)) {
            return terrainName(step[StepPos.TERRAIN]);
        }
        var block = blockLabel(plan, index);
        if (block != null) {
            return block;
        }
        return plan.label != null ? plan.label : Words.WORKOUT;
    }

    function left(session) {
        var rest = session.remaining();
        if (rest == null) {
            return null;
        }
        return Words.LEFT + (rest[0] ? Format.distance(rest[1]) : Format.clock(Format.round(rest[1])));
    }

    function top(session) {
        var screen = session.screen();
        if (screen == Screen.WAITING) {
            var first = session.plan.steps[0];
            var size = length(first);
            return size.length() == 0 ? stepName(session.plan, 0) : stepName(session.plan, 0) + Words.SEP + size;
        }
        if (screen == Screen.FREE) {
            return Words.FREE + Words.SEP + Format.tenths(session.distance) + Words.KM;
        }
        if (screen == Screen.DONE) {
            return Words.DONE + Words.SEP + Format.tenths(session.distance) + Words.KM;
        }
        if (screen == Screen.NO_PLAN) {
            return noPlanTop(session);
        }
        return planTop(session);
    }

    function planTop(session) {
        var plan = session.plan;
        var index = session.index;
        var step = plan.steps[index];
        var kind = step[StepPos.KIND];
        var name = stepName(plan, index);
        var remaining = left(session);
        if (kind == StepKind.REST) {
            var next = plan.nextWork(index);
            if (next != null && plan.steps[next][StepPos.REPS] > 0) {
                return name + Words.SEP + Words.NEXT + plan.steps[next][StepPos.REP].format("%d") + "/" + plan.steps[next][StepPos.REPS].format("%d");
            }
            return remaining == null ? name : name + Words.SEP + remaining;
        }
        if (kind == StepKind.WORK || kind == StepKind.STRIDE) {
            name += counter(step[StepPos.REP], step[StepPos.REPS]);
            return remaining == null ? name : name + Words.SEP + remaining;
        }
        if (isClimb(step) || blockLabel(plan, index) != null) {
            return remaining == null ? name : name + Words.SEP + remaining;
        }
        return name + Words.SEP + Format.tenths(session.distance) + Words.SLASH + Format.km(plan.total) + Words.KM;
    }

    function noPlanName(stepInfo) {
        if (stepInfo == null) {
            return Words.RUN;
        }
        var intensity = stepInfo[NativeStep.INTENSITY];
        if (intensity == Intensity.WARMUP) {
            return Words.WARMUP;
        }
        if (intensity == Intensity.COOLDOWN) {
            return Words.COOLDOWN;
        }
        if (intensity == Intensity.REST || intensity == Intensity.RECOVERY) {
            return Words.REST;
        }
        if (intensity == Intensity.INTERVAL || stepInfo[NativeStep.REP] > 0) {
            return Words.WORK + counter(stepInfo[NativeStep.REP], 0);
        }
        return Words.RUN;
    }

    function noPlanTop(session) {
        var remaining = left(session);
        var name = noPlanName(session.stepInfo);
        if (remaining != null) {
            return name + Words.SEP + remaining;
        }
        return name + Words.SEP + Format.tenths(session.stepMeters()) + Words.KM;
    }

    function driftAlert(value) {
        return Words.DRIFT + Format.round(value).format("%d") + Words.PERCENT + Words.EASE;
    }

    function bottom(session) {
        var screen = session.screen();
        if (screen == Screen.WAITING) {
            return [session.gpsReady ? Words.GPS_READY : Words.WAIT_GPS, Palette.DIM];
        }
        if (session.driftAlert()) {
            return [driftAlert(session.drift.value()), Palette.YELLOW];
        }
        if (screen == Screen.FREE) {
            return [Words.NO_APP_WORKOUT, Palette.DIM];
        }
        if (screen == Screen.NO_PLAN) {
            return [Words.NO_PLAN, Palette.DIM];
        }
        if (screen != Screen.PLAN) {
            return null;
        }
        var mode = session.mode();
        var text = mode == Mode.STEADY ? nextLine(session) : lastWork(session);
        return text == null ? null : [text, Palette.SOFT];
    }

    function middleText(band) {
        var middle = Pace.middle(band);
        return middle == null ? null : Format.pace(middle);
    }

    function withPace(text, band) {
        var pace = middleText(band);
        return pace == null ? text : text + Words.SEP + pace;
    }

    function nextLine(session) {
        var plan = session.plan;
        var index = session.index;
        var next = plan.step(index + 1);
        if (next == null) {
            return null;
        }
        var current = plan.steps[index];
        var currentTerrain = current[StepPos.TERRAIN];
        var remaining = session.remaining();
        if (isClimb(next) && !isClimb(current) && (currentTerrain == Terrain.FLAT || currentTerrain == Terrain.NONE) && remaining != null && remaining[0]) {
            return withPace(terrainName(next[StepPos.TERRAIN]) + Words.IN + Format.distance(remaining[1]), session.bandFor(index + 1));
        }
        return Words.AFTER + describe(session, index + 1);
    }

    function describe(session, index) {
        var plan = session.plan;
        var step = plan.steps[index];
        var kind = step[StepPos.KIND];
        var band = session.bandFor(index);
        if (kind == StepKind.REST) {
            return stepName(plan, index) + " " + length(step);
        }
        if (kind == StepKind.WORK || kind == StepKind.STRIDE) {
            return withPace(stepName(plan, index) + " " + length(step), band);
        }
        if (kind == StepKind.STEADY) {
            var sameEtapa = index > 0 && plan.steps[index - 1][StepPos.RING] == step[StepPos.RING];
            var terrain = terrainName(step[StepPos.TERRAIN]);
            return withPace(terrain != null && sameEtapa ? terrain : stepName(plan, index), band);
        }
        return stepName(plan, index);
    }

    function lastWork(session) {
        var result = session.lastWork;
        if (result == null || result[0] == null) {
            return null;
        }
        var text = Words.LAST + (result[2] ? Format.pace(result[0]) : Format.clock(Format.round(result[0])));
        return result[1] == null ? text : text + Words.SEP + Format.signedSeconds(result[1]);
    }

    function restNext(session) {
        if (session.screen() != Screen.PLAN) {
            return null;
        }
        var next = session.plan.nextWork(session.index);
        if (next == null) {
            return null;
        }
        var text = Words.NEXT + length(session.plan.steps[next]);
        var band = session.bandFor(next);
        return band == null ? text : text + Words.SEP + Format.band(band[0], band[1]);
    }

    function restBig(session) {
        var rest = session.remaining();
        if (rest == null) {
            return Format.clock(Format.round(session.stepSeconds()));
        }
        return rest[0] ? Format.distance(rest[1]) : Format.clock(Format.round(rest[1]));
    }

    function word(state) {
        if (state == BandState.OK) {
            return Words.OK;
        }
        if (state == BandState.FAST) {
            return Words.HOLD;
        }
        if (state == BandState.SLOW) {
            return Words.LOOSEN;
        }
        return Words.IN_BAND;
    }

    function doneLine(session) {
        if (session.plan.hasWorkRing()) {
            var works = session.worksOnPace();
            return works[0].format("%d") + Words.OF + works[1].format("%d") + Words.WORKS_IN_BAND;
        }
        if (session.bandMeters <= 0) {
            return null;
        }
        return Format.round(session.inBandMeters / 1000.0).format("%d") + Words.OF + Format.round(session.bandMeters / 1000.0).format("%d") + Words.KM_IN_BAND;
    }

    function doneDrift(session) {
        var value = session.driftValue();
        return value == null ? null : Words.DRIFT + Format.round(value).format("%d") + Words.PERCENT;
    }

    function dropPrefix(text, prefix) {
        return text.substring(prefix.length(), text.length());
    }

    function splitTop(text) {
        if (text == null) {
            return [null, null];
        }
        var at = text.find(Words.SEP);
        if (at == null) {
            return [text, null];
        }
        return [text.substring(0, at), text.substring(at + Words.SEP.length(), text.length())];
    }

    function splitBottom(text) {
        if (text == null) {
            return [null, null];
        }
        if (text.find(Words.AFTER) == 0) {
            return [Words.AFTER_LABEL, dropPrefix(text, Words.AFTER)];
        }
        if (text.find(Words.LAST) == 0) {
            return [Words.LAST_LABEL, dropPrefix(text, Words.LAST)];
        }
        return [null, text];
    }

    function restNextValue(session) {
        var text = restNext(session);
        if (text == null || top(session).find(Words.NEXT) == null) {
            return text;
        }
        return dropPrefix(text, Words.NEXT);
    }
}
