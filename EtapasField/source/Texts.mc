import Toybox.Lang;

module Texts {
    function header(session) {
        if (session.screen() == Screen.DONE) {
            return Words.DONE;
        }
        var plan = session.plan;
        return plan.label + Words.SEP + Format.tenths(session.doneMeters()) + Words.OF + Format.km(plan.total) + Words.KM;
    }

    function footer(session) {
        if (session.screen() == Screen.DONE) {
            return Format.tenths(session.doneMeters()) + Words.KM + Words.SEP + Format.pace(session.averagePace());
        }
        var left = session.remainingMeters();
        return left == null ? null : Words.LEFT + Format.tenths(left) + Words.KM;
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
        return left[1] < TimeText.SECONDS_UNTIL ? Format.seconds(left[1]) : Format.clock(Format.round(left[1]));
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
        return blockTarget(session.plan.block(session.currentBlock()));
    }

    function detail(session) {
        var screen = session.screen();
        if (screen == Screen.WAITING) {
            return session.gpsReady ? Words.GPS_READY : Words.WAIT_GPS;
        }
        if (screen == Screen.FREE) {
            return Format.tenths(session.doneMeters()) + Words.KM;
        }
        if (screen == Screen.NO_PLAN) {
            var nativeLeft = session.remaining();
            return nativeLeft == null ? Format.tenths(session.stepMeters()) + Words.KM : Words.LEFT + amount(nativeLeft);
        }
        if (screen != Screen.PLAN) {
            return null;
        }
        var plan = session.plan;
        var step = plan.steps[session.index];
        if (plan.block(plan.blockOf(session.index))[BlockPos.KIND] == BlockKind.SERIES) {
            return seriesDetail(session, step);
        }
        var terrain = terrainName(step[StepPos.TERRAIN]);
        var left = session.stepRemaining();
        if (terrain != null && left != null) {
            return terrain + Words.UNTIL + Format.tenths(session.doneMeters() + left);
        }
        var blockLeft = session.blockRemaining();
        return blockLeft == null ? null : Words.LEFT + amount(blockLeft);
    }

    function seriesDetail(session, step) {
        var kind = step[StepPos.KIND];
        var name = null;
        if (session.plan.isRep(session.index)) {
            name = (kind == StepKind.STRIDE ? Words.STRIDE : Words.WORK) + Words.SPACE + session.currentRep().format("%d");
        } else if (kind == StepKind.REST) {
            name = step[StepPos.METERS] > 0 ? Words.JOG : Words.PAUSE;
        }
        var left = session.remaining();
        if (left == null) {
            return name;
        }
        if (name == null) {
            return Words.LEFT + amount(left);
        }
        return name + Words.SEP + Words.LEFT_INLINE + amount(left);
    }

    function currentPace(session) {
        var screen = session.screen();
        if (screen == Screen.WAITING || screen == Screen.DONE) {
            return null;
        }
        var pace = session.displayPace();
        return pace == null ? null : Format.pace(pace);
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
