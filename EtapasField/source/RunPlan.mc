import Toybox.Lang;

class RunPlan {
    var day;
    var label;
    var total;
    var steps;
    var blocks;

    static function parse(raw, today) {
        if (!(raw instanceof Dictionary) || !RunPlan.knownKeys(raw)) {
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
        var label = raw[RunKeys.LABEL];
        if (!RunPlan.validName(label, RunLimits.MAX_LABEL)) {
            return null;
        }
        var blocks = RunPlan.parseBlocks(raw[RunKeys.BLOCKS]);
        if (blocks == null) {
            return null;
        }
        var steps = RunPlan.parseSteps(raw[RunKeys.STEPS], blocks.size());
        if (steps == null) {
            return null;
        }
        return new RunPlan(day, label, total, steps, blocks);
    }

    static function knownKeys(raw) {
        var keys = raw.keys();
        var allowed = [RunKeys.VERSION, RunKeys.DAY, RunKeys.LABEL, RunKeys.TOTAL, RunKeys.STEPS, RunKeys.BLOCKS];
        for (var i = 0; i < keys.size(); i++) {
            if (!(keys[i] instanceof String) || allowed.indexOf(keys[i]) < 0) {
                return false;
            }
        }
        return true;
    }

    static function isInt(value) {
        return value instanceof Number || value instanceof Long;
    }

    static function inRange(value, low, high) {
        return RunPlan.isInt(value) && value >= low && value <= high;
    }

    static function validName(name, max) {
        return name instanceof String && name.length() > 0 && name.length() <= max && name.find("\n") == null && name.find("\r") == null;
    }

    static function isPace(value) {
        return RunPlan.isInt(value) && (value == 0 || (value >= RunLimits.MIN_PACE && value <= RunLimits.MAX_PACE));
    }

    static function parseBlocks(raw) {
        if (!(raw instanceof Array) || raw.size() == 0 || raw.size() > RunLimits.MAX_BLOCKS) {
            return null;
        }
        for (var i = 0; i < raw.size(); i++) {
            if (!RunPlan.validBlock(raw[i])) {
                return null;
            }
        }
        return raw;
    }

    static function validBlock(block) {
        if (!(block instanceof Array) || block.size() != BlockPos.SIZE) {
            return false;
        }
        return RunPlan.inRange(block[BlockPos.KIND], 0, BlockKind.MAX)
            && RunPlan.inRange(block[BlockPos.METERS], 0, RunLimits.MAX_TOTAL)
            && RunPlan.isPace(block[BlockPos.SLOW])
            && RunPlan.isPace(block[BlockPos.FAST])
            && RunPlan.inRange(block[BlockPos.REPS], 0, RunLimits.MAX_STEPS)
            && RunPlan.validName(block[BlockPos.NAME], RunLimits.MAX_BLOCK_NAME);
    }

    static function parseSteps(raw, blockCount) {
        if (!(raw instanceof Array) || raw.size() == 0 || raw.size() > RunLimits.MAX_STEPS) {
            return null;
        }
        for (var i = 0; i < raw.size(); i++) {
            if (!RunPlan.validStep(raw[i], blockCount)) {
                return null;
            }
        }
        return raw;
    }

    static function validStep(step, blockCount) {
        if (!(step instanceof Array) || step.size() != StepPos.SIZE) {
            return false;
        }
        return RunPlan.inRange(step[StepPos.KIND], 0, StepKind.MAX)
            && RunPlan.inRange(step[StepPos.METERS], 0, RunLimits.MAX_METERS)
            && RunPlan.inRange(step[StepPos.SECONDS], 0, RunLimits.MAX_SECONDS)
            && RunPlan.isPace(step[StepPos.SLOW])
            && RunPlan.isPace(step[StepPos.FAST])
            && RunPlan.inRange(step[StepPos.BLOCK], 0, blockCount - 1)
            && RunPlan.inRange(step[StepPos.TERRAIN], 0, Terrain.MAX)
            && RunPlan.inRange(step[StepPos.REP], 0, RunLimits.MAX_STEPS)
            && RunPlan.inRange(step[StepPos.REPS], 0, RunLimits.MAX_STEPS)
            && RunPlan.inRange(step[StepPos.RESERVED], 0, 0)
            && RunPlan.inRange(step[StepPos.ZONE], 0, RunLimits.MAX_ZONE);
    }

    function initialize(aDay, aLabel, aTotal, aSteps, aBlocks) {
        day = aDay;
        label = aLabel;
        total = aTotal;
        steps = aSteps;
        blocks = aBlocks;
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

    function isRep(index) {
        return blocks[blockOf(index)][BlockPos.KIND] == BlockKind.SERIES && steps[index][StepPos.REP] > 0;
    }

    function blockCount() {
        return blocks.size();
    }

    function block(index) {
        return index >= 0 && index < blocks.size() ? blocks[index] : null;
    }

    function blockOf(stepIndex) {
        return steps[stepIndex][StepPos.BLOCK];
    }

    function window(current) {
        var count = blocks.size();
        var start = current - BlockWindow.BEFORE;
        if (start < 0) {
            start = 0;
        }
        var end = start + BlockWindow.SIZE;
        if (end > count) {
            end = count;
            start = count - BlockWindow.SIZE;
            if (start < 0) {
                start = 0;
            }
        }
        return [start, end];
    }

    function runBand(index) {
        var step = steps[index];
        if (step[StepPos.SLOW] <= 0 || step[StepPos.FAST] <= 0) {
            return null;
        }
        return [step[StepPos.SLOW].toFloat(), step[StepPos.FAST].toFloat()];
    }

    function pageCount() {
        var count = blocks.size();
        return (count + BlockWindow.SIZE - 1) / BlockWindow.SIZE;
    }

    function page(number) {
        var count = blocks.size();
        var start = number * BlockWindow.SIZE;
        if (start + BlockWindow.SIZE > count) {
            start = count - BlockWindow.SIZE;
        }
        if (start < 0) {
            start = 0;
        }
        var end = start + BlockWindow.SIZE;
        return [start, end > count ? count : end];
    }
}
