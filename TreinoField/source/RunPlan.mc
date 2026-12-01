import Toybox.Lang;

class RunPlan {
    var day;
    var label;
    var total;
    var steps;
    var ring;
    var heat;
    var blocks;
    var blockCount = 0;
    var etapaSeconds;

    static function parse(raw, today) {
        if (!(raw instanceof Dictionary)) {
            return null;
        }
        if (!RunPlan.isInt(raw[RunKeys.VERSION]) || raw[RunKeys.VERSION] != RunLimits.VERSION) {
            return null;
        }
        var day = raw[RunKeys.DAY];
        if (!(day instanceof String) || (today != null && !day.equals(today))) {
            return null;
        }
        var total = raw[RunKeys.TOTAL];
        if (!RunPlan.inRange(total, 0, RunLimits.MAX_TOTAL)) {
            return null;
        }
        var ring = RunPlan.parseRing(raw[RunKeys.RING]);
        var heat = RunPlan.parseHeat(raw[RunKeys.HEAT]);
        if (ring == null || heat == null) {
            return null;
        }
        var steps = RunPlan.parseSteps(raw[RunKeys.STEPS], ring.size());
        if (steps == null) {
            return null;
        }
        var label = raw[RunKeys.LABEL];
        if (label != null && !RunPlan.validLabel(label)) {
            return null;
        }
        var plan = new RunPlan(day, total, steps, ring, heat);
        plan.label = label;
        return plan;
    }

    static function isInt(value) {
        return value instanceof Number || value instanceof Long;
    }

    static function inRange(value, low, high) {
        return RunPlan.isInt(value) && value >= low && value <= high;
    }

    static function validLabel(label) {
        return label instanceof String && label.length() > 0 && label.length() <= RunLimits.MAX_LABEL && label.find("\n") == null;
    }

    static function isPace(value) {
        return RunPlan.isInt(value) && (value == 0 || (value >= RunLimits.MIN_PACE && value <= RunLimits.MAX_PACE));
    }

    static function parseRing(raw) {
        if (!(raw instanceof Array) || raw.size() > RunLimits.MAX_RING) {
            return null;
        }
        for (var i = 0; i < raw.size(); i++) {
            var item = raw[i];
            if (!(item instanceof Array) || item.size() != 2) {
                return null;
            }
            if (!RunPlan.inRange(item[0], 0, RingKind.MAX) || !RunPlan.inRange(item[1], 0, RunLimits.MAX_TOTAL)) {
                return null;
            }
        }
        return raw;
    }

    static function parseHeat(raw) {
        if (raw == null) {
            return [];
        }
        if (!(raw instanceof Array) || raw.size() > RunLimits.MAX_HEAT) {
            return null;
        }
        for (var i = 0; i < raw.size(); i++) {
            var item = raw[i];
            if (!(item instanceof Array) || item.size() != 2 || !RunPlan.isInt(item[0])) {
                return null;
            }
            if (!RunPlan.inRange(item[1], -RunLimits.MAX_DELTA, RunLimits.MAX_DELTA)) {
                return null;
            }
            if (i > 0 && item[0] <= raw[i - 1][0]) {
                return null;
            }
        }
        return raw;
    }

    static function parseSteps(raw, ringSize) {
        if (!(raw instanceof Array) || raw.size() == 0 || raw.size() > RunLimits.MAX_STEPS) {
            return null;
        }
        for (var i = 0; i < raw.size(); i++) {
            if (!RunPlan.validStep(raw[i], ringSize)) {
                return null;
            }
        }
        return raw;
    }

    static function validStep(step, ringSize) {
        if (!(step instanceof Array) || (step.size() != StepPos.SIZE && step.size() != StepPos.SIZE_V1)) {
            return false;
        }
        if (step.size() == StepPos.SIZE && !RunPlan.inRange(step[StepPos.ZONE], 0, RunLimits.MAX_ZONE)) {
            return false;
        }
        return RunPlan.inRange(step[StepPos.KIND], 0, StepKind.MAX)
            && RunPlan.inRange(step[StepPos.METERS], 0, RunLimits.MAX_METERS)
            && RunPlan.inRange(step[StepPos.SECONDS], 0, RunLimits.MAX_SECONDS)
            && RunPlan.isPace(step[StepPos.SLOW])
            && RunPlan.isPace(step[StepPos.FAST])
            && RunPlan.inRange(step[StepPos.RING], -1, ringSize - 1)
            && RunPlan.inRange(step[StepPos.TERRAIN], 0, Terrain.MAX)
            && RunPlan.inRange(step[StepPos.REP], 0, RunLimits.MAX_STEPS)
            && RunPlan.inRange(step[StepPos.REPS], 0, RunLimits.MAX_STEPS)
            && RunPlan.inRange(step[StepPos.HEAT], 0, 1);
    }

    function initialize(aDay, aTotal, aSteps, aRing, aHeat) {
        day = aDay;
        total = aTotal;
        steps = aSteps;
        ring = aRing;
        heat = aHeat;
        countBlocks();
        measureEtapas();
    }

    private function countBlocks() {
        blocks = new [steps.size()];
        var lastRing = -2;
        for (var i = 0; i < steps.size(); i++) {
            var step = steps[i];
            if (step[StepPos.KIND] != StepKind.STEADY) {
                continue;
            }
            var segment = step[StepPos.RING];
            if (segment < 0 || segment != lastRing) {
                blockCount += 1;
                lastRing = segment;
            }
            blocks[i] = blockCount;
        }
        if (blockCount < 2) {
            blockCount = 0;
        }
    }

    private function measureEtapas() {
        etapaSeconds = new [ring.size()];
        for (var r = 0; r < ring.size(); r++) {
            etapaSeconds[r] = 0;
        }
        for (var i = 0; i < steps.size(); i++) {
            var segment = steps[i][StepPos.RING];
            if (segment >= 0) {
                etapaSeconds[segment] += stepSeconds(i);
            }
        }
    }

    function size() {
        return steps.size();
    }

    function step(index) {
        return index >= 0 && index < steps.size() ? steps[index] : null;
    }

    function kind(index) {
        return steps[index][StepPos.KIND];
    }

    function runBand(index) {
        var step = steps[index];
        if (step[StepPos.SLOW] <= 0 || step[StepPos.FAST] <= 0) {
            return null;
        }
        return [step[StepPos.SLOW].toFloat(), step[StepPos.FAST].toFloat()];
    }

    function stepSeconds(index) {
        var step = steps[index];
        if (step[StepPos.SECONDS] > 0) {
            return step[StepPos.SECONDS];
        }
        var band = runBand(index);
        var pace = band == null ? PaceRules.FALLBACK : Pace.middle(band);
        return step[StepPos.METERS] * pace / 1000.0;
    }

    function heatDelta(epoch) {
        if (heat.size() == 0) {
            return 0.0;
        }
        if (epoch <= heat[0][0]) {
            return heat[0][1].toFloat();
        }
        for (var i = 1; i < heat.size(); i++) {
            if (epoch <= heat[i][0]) {
                var from = heat[i - 1];
                var to = heat[i];
                var fraction = (epoch - from[0]).toFloat() / (to[0] - from[0]);
                return from[1] + (to[1] - from[1]) * fraction;
            }
        }
        return heat[heat.size() - 1][1].toFloat();
    }

    function withHeat(index, band, epoch) {
        if (band == null || steps[index][StepPos.HEAT] != 1) {
            return band;
        }
        var delta = heatDelta(epoch);
        return [band[0] + delta, band[1] + delta];
    }

    function driftEligible(segment) {
        if (segment < 0 || ring[segment][0] != RingKind.STEADY || etapaSeconds[segment] < DriftRules.MIN_ETAPA_S) {
            return false;
        }
        for (var i = 0; i < steps.size(); i++) {
            if (steps[i][StepPos.RING] == segment && steps[i][StepPos.KIND] == StepKind.STEADY) {
                return true;
            }
        }
        return false;
    }

    function zone(index) {
        var step = steps[index];
        return step.size() > StepPos.ZONE ? step[StepPos.ZONE] : 0;
    }

    function driftLimit(segment) {
        for (var i = 0; i < steps.size(); i++) {
            if (steps[i][StepPos.RING] == segment && zone(i) > 0) {
                return zone(i) <= RunLimits.EASY_ZONE ? DriftRules.EASY_LIMIT : DriftRules.HARD_LIMIT;
            }
        }
        for (var i = 0; i < steps.size(); i++) {
            if (steps[i][StepPos.RING] == segment) {
                var band = runBand(i);
                if (band != null) {
                    return band[0] - band[1] >= DriftRules.EASY_WIDTH_S ? DriftRules.EASY_LIMIT : DriftRules.HARD_LIMIT;
                }
            }
        }
        return DriftRules.EASY_LIMIT;
    }

    function nextWork(index) {
        for (var i = index + 1; i < steps.size(); i++) {
            var kind = steps[i][StepPos.KIND];
            if (kind == StepKind.WORK) {
                return i;
            }
            if (kind != StepKind.REST) {
                return null;
            }
        }
        return null;
    }

    function previousWork(index) {
        for (var i = index - 1; i >= 0; i--) {
            if (steps[i][StepPos.KIND] == StepKind.WORK) {
                return i;
            }
        }
        return null;
    }

    function hasWorkRing() {
        for (var r = 0; r < ring.size(); r++) {
            if (ring[r][0] == RingKind.WORK) {
                return true;
            }
        }
        return false;
    }
}
