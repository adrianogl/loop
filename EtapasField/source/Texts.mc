import Toybox.Lang;

module Texts {
    function total(session) {
        return Format.tenths(session.doneMeters()) + Words.OF + Format.km(session.plan.total) + Words.KM;
    }

    function result(session) {
        return Format.tenths(session.doneMeters()) + Words.KM + Words.SEP + Format.pace(session.averagePace());
    }

    function gps(session) {
        return session.gpsReady ? Words.GPS_READY : Words.WAIT_GPS;
    }

    function target(slow, fast) {
        if (slow == null || fast == null || slow <= 0 || fast <= 0) {
            return Words.NO_BAND;
        }
        return Format.band(slow, fast);
    }

    function blockTarget(block) {
        return target(block[BlockPos.SLOW], block[BlockPos.FAST]);
    }

    function nativeTarget(session) {
        var band = session.nativeBand();
        return band == null ? Words.NO_BAND : target(band[0], band[1]);
    }

    function amount(left) {
        if (left[0]) {
            return Format.distance(left[1]);
        }
        return Format.clock(Format.round(left[1]));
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

    function currentName(session) {
        var screen = session.screen();
        if (screen == Screen.FREE) {
            return Words.FREE_RUN;
        }
        if (screen == Screen.NO_PLAN) {
            return noPlanName(session.stepInfo);
        }
        return session.plan.block(session.currentBlock())[BlockPos.NAME];
    }

    function currentTarget(session) {
        var screen = session.screen();
        if (screen == Screen.FREE) {
            return null;
        }
        if (screen == Screen.NO_PLAN) {
            return nativeTarget(session);
        }
        if (session.restsInSeries()) {
            return session.plan.steps[session.index][StepPos.METERS] > 0 ? Words.JOG : Words.REST;
        }
        if (screen == Screen.PLAN && session.plan.steps[session.index][StepPos.TERRAIN] > 0) {
            var band = session.plan.runBand(session.index);
            if (band != null) {
                return target(band[0], band[1]);
            }
        }
        return blockTarget(session.plan.block(session.currentBlock()));
    }

    function leftColumn(session) {
        if (session.restsInSeries()) {
            var left = session.remaining();
            return [Words.LEFT, left == null ? Words.NO_PACE : amount(left)];
        }
        return [Words.NOW, Format.pace(session.shownPace())];
    }

    function rightColumn(session) {
        if (session.restsInSeries()) {
            return [Words.AFTER, afterRest(session)];
        }
        if (session.screen() != Screen.PLAN) {
            var nativeLeft = session.remaining();
            return nativeLeft == null ? [Words.COVERED, Format.tenths(session.stepMeters()) + Words.KM] : [Words.LEFT, amount(nativeLeft)];
        }
        var plan = session.plan;
        var inSeries = plan.block(plan.blockOf(session.index))[BlockPos.KIND] == BlockKind.SERIES;
        var terrain = terrainName(plan.steps[session.index][StepPos.TERRAIN]);
        var stepLeft = session.stepRemaining();
        if (!inSeries && terrain != null && stepLeft != null) {
            return [terrain, Format.distance(stepLeft)];
        }
        var left = inSeries ? session.remaining() : session.blockRemaining();
        return [Words.LEFT, left == null ? Words.NO_PACE : amount(left)];
    }

    function repName(session, stepIndex) {
        var name = session.plan.kind(stepIndex) == StepKind.STRIDE ? Words.STRIDE : Words.WORK;
        return name + Words.SPACE + session.repNumber(stepIndex).format("%d");
    }

    function afterRest(session) {
        var plan = session.plan;
        var next = session.index + 1;
        if (next >= plan.size()) {
            return Words.END;
        }
        return plan.isRep(next) ? repName(session, next) : plan.block(plan.blockOf(next))[BlockPos.NAME];
    }

    function next(session) {
        var lines = [];
        var plan = session.plan;
        var current = session.currentBlock();
        if (plan == null || current < 0 || !(session.screen() == Screen.PLAN || session.screen() == Screen.WAITING)) {
            return lines;
        }
        var step = session.index + 1;
        if (session.screen() == Screen.PLAN && plan.isRep(session.index) && step < plan.size() && plan.blockOf(step) == current) {
            lines.add(plan.kind(step) == StepKind.REST ? restLine(plan.steps[step]) : repName(session, step));
        }
        var first = current + 1;
        if (session.restsInSeries() && step < plan.size() && plan.blockOf(step) != current && !plan.isRep(step)) {
            first += 1;
        }
        for (var i = first; i < plan.blockCount() && lines.size() < NextLines.MAX; i++) {
            lines.add(lines.size() == 0 ? blockLine(plan.block(i)) : plan.block(i)[BlockPos.NAME]);
        }
        return lines;
    }

    function restLine(step) {
        if (step[StepPos.METERS] > 0) {
            return Words.NEXT_JOG + Format.distance(step[StepPos.METERS]);
        }
        if (step[StepPos.SECONDS] <= 0) {
            return Words.REST;
        }
        return Words.NEXT_PAUSE + Format.clock(step[StepPos.SECONDS]);
    }

    function blockLine(block) {
        if (block[BlockPos.SLOW] <= 0 || block[BlockPos.FAST] <= 0) {
            return block[BlockPos.NAME];
        }
        return block[BlockPos.NAME] + Words.SEP + blockTarget(block);
    }

    function donePace(session, blockIndex) {
        var pace = session.blockPace(blockIndex);
        return pace == null ? null : Format.pace(pace);
    }

    function startedReps(results) {
        var count = 0;
        for (var i = 0; i < results.size(); i++) {
            if (results[i] != RepState.PENDING) {
                count += 1;
            }
        }
        return count;
    }

    function compact(session) {
        var screen = session.screen();
        if (screen == Screen.DONE) {
            return Words.DONE;
        }
        var name = currentName(session);
        if (screen != Screen.PLAN && screen != Screen.WAITING) {
            return name;
        }
        var index = session.currentBlock();
        if (session.plan.block(index)[BlockPos.KIND] != BlockKind.SERIES) {
            return name;
        }
        var results = session.repResults(index);
        var started = startedReps(results);
        if (started == 0) {
            return name;
        }
        return name + Words.SPACE + started.format("%d") + Words.SLASH + results.size().format("%d");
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
            var rep = stepInfo[NativeStep.REP];
            return rep != null && rep > 0 ? Words.WORK + Words.SPACE + rep.format("%d") : Words.WORK;
        }
        return Words.RUN;
    }
}
