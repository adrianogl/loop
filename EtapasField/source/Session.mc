import Toybox.Lang;

class Session {
    var services;
    var plan = null;
    var mismatch;
    var workoutStarted;
    var started;
    var index;
    var pendingCheck;
    var stepInfo;
    var timerMs;
    var distance;
    var gpsReady;
    var stepStartMs;
    var stepStartDistance;
    var window;
    var repStates;
    var blockSeconds;
    var blockMeters;

    function initialize(aServices) {
        services = aServices;
        window = new PaceWindow();
        reset();
    }

    function reset() {
        mismatch = false;
        workoutStarted = false;
        started = false;
        index = 0;
        pendingCheck = false;
        stepInfo = null;
        timerMs = 0;
        distance = 0.0;
        gpsReady = false;
        stepStartMs = 0;
        stepStartDistance = 0.0;
        window.reset();
        clearResults();
    }

    private function clearResults() {
        repStates = {};
        blockSeconds = {};
        blockMeters = {};
    }

    function setPlan(aPlan) {
        plan = aPlan;
        if (plan != null && workoutStarted) {
            pendingCheck = true;
        }
    }

    function onWorkoutStarted() {
        workoutStarted = true;
        mismatch = false;
        index = 0;
        clearResults();
        startStep();
    }

    function onStepComplete() {
        if (workoutStarted) {
            finishStep();
        }
        index += 1;
        startStep();
    }

    private function startStep() {
        stepStartMs = timerMs;
        stepStartDistance = distance;
        pendingCheck = true;
    }

    private function finishStep() {
        if (!planActive() || index >= plan.size()) {
            return;
        }
        var step = plan.steps[index];
        var seconds = stepSeconds();
        var meters = stepMeters();
        var band = currentBand();
        if (plan.isRep(index)) {
            repStates[index] = Session.repState(seconds, meters, band);
        }
        if (countsForPace(index)) {
            var block = plan.blockOf(index);
            blockSeconds[block] = valueOr(blockSeconds[block]) + seconds;
            blockMeters[block] = valueOr(blockMeters[block]) + meters;
        }
    }

    static function repState(seconds, meters, band) {
        var pace = Pace.average(seconds, meters);
        if (band == null || pace == null) {
            return RepState.ON_PACE;
        }
        return Pace.state(pace, band, 0) == BandState.OK ? RepState.ON_PACE : RepState.OFF_PACE;
    }

    private function countsForPace(stepIndex) {
        var block = plan.block(plan.blockOf(stepIndex));
        return block[BlockPos.KIND] != BlockKind.SERIES || plan.isRep(stepIndex);
    }

    private function valueOr(value) {
        return value == null ? 0.0 : value;
    }

    function finished() {
        return planActive() && index >= plan.size();
    }

    function currentBlock() {
        if (plan == null || mismatch) {
            return -1;
        }
        return plan.blockOf(index < plan.size() ? index : plan.size() - 1);
    }

    function blockDone(blockIndex) {
        if (!planActive()) {
            return false;
        }
        return finished() || plan.blockOf(index) > blockIndex;
    }

    function blockPace(blockIndex) {
        var block = plan == null ? null : plan.block(blockIndex);
        if (block == null || block[BlockPos.METERS] <= 0 || !blockDone(blockIndex)) {
            return null;
        }
        var meters = blockMeters[blockIndex];
        return meters == null ? null : Pace.average(blockSeconds[blockIndex], meters);
    }

    function repResults(blockIndex) {
        var results = [];
        if (plan == null || plan.block(blockIndex) == null) {
            return results;
        }
        for (var i = 0; i < plan.size(); i++) {
            if (plan.blockOf(i) == blockIndex && plan.isRep(i)) {
                results.add(repResultAt(i));
            }
        }
        return results;
    }

    private function repResultAt(stepIndex) {
        var state = repStates[stepIndex];
        if (state != null) {
            return state;
        }
        return planActive() && stepIndex == index ? RepState.CURRENT : RepState.PENDING;
    }

    function restsInSeries() {
        return screen() == Screen.PLAN && plan.kind(index) == StepKind.REST && plan.block(plan.blockOf(index))[BlockPos.KIND] == BlockKind.SERIES;
    }

    function repNumber(stepIndex) {
        var count = 0;
        for (var i = 0; i <= stepIndex; i++) {
            if (plan.blockOf(i) == plan.blockOf(stepIndex) && plan.isRep(i)) {
                count += 1;
            }
        }
        return count;
    }

    function workoutProgress() {
        var left = remainingMeters();
        if (left == null || !planActive()) {
            return 0.0;
        }
        var total = distance + left;
        if (total < plan.total) {
            total = plan.total;
        }
        return total > 0 ? distance / total : 0.0;
    }

    function stepRemaining() {
        var left = remaining();
        return left != null && left[0] ? left[1] : null;
    }

    function stepProgress() {
        var total = stepTotal();
        if (total == null || total[1] <= 0) {
            return 0.0;
        }
        var done = total[0] ? stepMeters() : stepSeconds();
        return done >= total[1] ? 1.0 : done / total[1];
    }

    private function stepTotal() {
        var current = screen();
        if (current == Screen.PLAN) {
            var step = plan.steps[index];
            if (step[StepPos.METERS] > 0) {
                return [true, step[StepPos.METERS]];
            }
            return [false, step[StepPos.SECONDS]];
        }
        if (current == Screen.NO_PLAN && stepInfo != null && stepInfo[NativeStep.DURATION_VALUE] != null) {
            var value = stepInfo[NativeStep.DURATION_VALUE];
            if (stepInfo[NativeStep.DURATION_TYPE] == NativeStep.DISTANCE) {
                return [true, Session.nativeMeters(value)];
            }
            if (stepInfo[NativeStep.DURATION_TYPE] == NativeStep.TIME) {
                return [false, Session.nativeSeconds(value)];
            }
        }
        return null;
    }

    function blockRemaining() {
        var left = screen() == Screen.PLAN ? remaining() : null;
        if (left == null) {
            return null;
        }
        var block = plan.blockOf(index);
        var position = left[0] ? StepPos.METERS : StepPos.SECONDS;
        var value = left[1];
        for (var i = index + 1; i < plan.size() && plan.blockOf(i) == block; i++) {
            var step = plan.steps[i];
            if ((step[StepPos.METERS] > 0) == left[0]) {
                value += step[position];
            }
        }
        return [left[0], value];
    }

    function blockProgress() {
        if (!planActive()) {
            return 0.0;
        }
        if (index >= plan.size()) {
            return 1.0;
        }
        var block = plan.blockOf(index);
        var plannedMeters = 0.0;
        var metersDone = 0.0;
        var plannedSeconds = 0.0;
        var secondsDone = 0.0;
        for (var i = 0; i < plan.size(); i++) {
            if (plan.blockOf(i) != block) {
                continue;
            }
            var step = plan.steps[i];
            plannedMeters += step[StepPos.METERS];
            plannedSeconds += step[StepPos.SECONDS];
            if (i < index) {
                metersDone += step[StepPos.METERS];
                secondsDone += step[StepPos.SECONDS];
            } else if (i == index) {
                metersDone += atMost(stepMeters(), step[StepPos.METERS]);
                secondsDone += atMost(stepSeconds(), step[StepPos.SECONDS]);
            }
        }
        if (plannedMeters > 0) {
            return metersDone / plannedMeters;
        }
        return plannedSeconds > 0 ? secondsDone / plannedSeconds : 0.0;
    }

    private function atMost(value, limit) {
        return value > limit ? limit : value;
    }

    function doneMeters() {
        return distance;
    }

    function remainingMeters() {
        if (plan == null || mismatch) {
            return null;
        }
        if (index >= plan.size()) {
            return 0.0;
        }
        var current = plan.steps[index][StepPos.METERS];
        var left = clampZero(current - (planActive() ? stepMeters() : 0.0));
        for (var i = index + 1; i < plan.size(); i++) {
            left += plan.steps[i][StepPos.METERS];
        }
        return left;
    }

    function update(aTimerMs, aDistance, aHeartRate, timerOn, aGpsReady) {
        stepInfo = services.nativeStep();
        gpsReady = aGpsReady;
        var newTimer = aTimerMs == null ? timerMs : aTimerMs;
        var newDistance = aDistance == null ? distance : aDistance.toFloat();
        var seconds = (newTimer - timerMs) / 1000.0;
        timerMs = newTimer;
        distance = newDistance;
        if (timerOn) {
            started = true;
        }
        if (pendingCheck) {
            checkDuration();
        }
        if (!timerOn || seconds <= 0) {
            return;
        }
        window.add(timerMs, distance);
    }

    private function checkDuration() {
        if (plan == null || !workoutStarted || index >= plan.size()) {
            pendingCheck = false;
            return;
        }
        if (stepInfo == null) {
            return;
        }
        pendingCheck = false;
        if (!Session.durationMatches(plan.steps[index], stepInfo)) {
            mismatch = true;
        }
    }

    static function durationMatches(step, nativeStep) {
        var type = nativeStep[NativeStep.DURATION_TYPE];
        var value = nativeStep[NativeStep.DURATION_VALUE];
        if (step[StepPos.METERS] > 0) {
            return type == NativeStep.DISTANCE && value != null && Session.close(value, step[StepPos.METERS], DurationCheck.METERS, DurationCheck.CENTI);
        }
        if (step[StepPos.SECONDS] > 0) {
            return type == NativeStep.TIME && value != null && Session.close(value, step[StepPos.SECONDS], DurationCheck.SECONDS, DurationCheck.MILLI);
        }
        return true;
    }

    static function close(value, expected, tolerance, scale) {
        var diff = value - expected;
        if (diff < 0) {
            diff = -diff;
        }
        if (diff <= tolerance) {
            return true;
        }
        diff = value / scale.toFloat() - expected;
        return diff <= tolerance && diff >= -tolerance;
    }

    static function nativeMeters(value) {
        return value > RunLimits.MAX_METERS ? value / DurationCheck.CENTI.toFloat() : value.toFloat();
    }

    static function nativeSeconds(value) {
        return value > RunLimits.MAX_SECONDS ? value / DurationCheck.MILLI.toFloat() : value.toFloat();
    }

    function planActive() {
        return plan != null && !mismatch && workoutStarted;
    }

    function screen() {
        if (!started) {
            if (plan != null) {
                return currentBlock() < 0 ? Screen.NO_PLAN : Screen.WAITING;
            }
            return stepInfo != null ? Screen.NO_PLAN : Screen.FREE;
        }
        if (planActive()) {
            return index >= plan.size() ? Screen.DONE : Screen.PLAN;
        }
        if (workoutStarted || stepInfo != null) {
            return Screen.NO_PLAN;
        }
        return Screen.FREE;
    }

    function mode() {
        var current = screen();
        if (current == Screen.PLAN) {
            if (plan.isRep(index)) {
                return Mode.WORK;
            }
            return plan.kind(index) == StepKind.REST ? Mode.REST : Mode.STEADY;
        }
        if (current == Screen.NO_PLAN && stepInfo != null) {
            var intensity = stepInfo[NativeStep.INTENSITY];
            if (intensity == Intensity.REST || intensity == Intensity.RECOVERY) {
                return Mode.REST;
            }
            if (intensity == Intensity.INTERVAL || (intensity == Intensity.ACTIVE && stepInfo[NativeStep.REP] > 0)) {
                return Mode.WORK;
            }
        }
        return Mode.STEADY;
    }

    function nativeBand() {
        if (stepInfo == null) {
            return null;
        }
        return Pace.fromSpeeds(stepInfo[NativeStep.LOW], stepInfo[NativeStep.HIGH]);
    }

    function currentBand() {
        var current = screen();
        if (current == Screen.WAITING) {
            return firstBand();
        }
        var band = nativeBand();
        if (current != Screen.PLAN) {
            return band;
        }
        return band != null ? band : plan.runBand(index);
    }

    function firstBand() {
        var band = nativeBand();
        return band != null ? band : plan.runBand(0);
    }

    function stepSeconds() {
        return (timerMs - stepStartMs) / 1000.0;
    }

    function stepMeters() {
        return distance - stepStartDistance;
    }

    function shownPace() {
        var current = screen();
        return current == Screen.WAITING || current == Screen.DONE ? null : displayPace();
    }

    function displayPace() {
        if (mode() == Mode.WORK) {
            var meters = stepMeters();
            if (meters < PaceRules.MIN_WORK_METERS) {
                return null;
            }
            return Pace.average(stepSeconds(), meters);
        }
        return window.pace();
    }

    function remaining() {
        var current = screen();
        if (current == Screen.PLAN) {
            var step = plan.steps[index];
            if (step[StepPos.METERS] > 0) {
                return [true, clampZero(step[StepPos.METERS] - stepMeters())];
            }
            if (step[StepPos.SECONDS] > 0) {
                return [false, clampZero(step[StepPos.SECONDS] - stepSeconds())];
            }
            return null;
        }
        if (current == Screen.NO_PLAN && stepInfo != null && stepInfo[NativeStep.DURATION_VALUE] != null) {
            var value = stepInfo[NativeStep.DURATION_VALUE];
            if (stepInfo[NativeStep.DURATION_TYPE] == NativeStep.DISTANCE) {
                return [true, clampZero(Session.nativeMeters(value) - stepMeters())];
            }
            if (stepInfo[NativeStep.DURATION_TYPE] == NativeStep.TIME) {
                return [false, clampZero(Session.nativeSeconds(value) - stepSeconds())];
            }
        }
        return null;
    }

    private function clampZero(value) {
        return value < 0 ? 0 : value;
    }

    function averagePace() {
        return Pace.average(timerMs / 1000.0, distance);
    }
}
