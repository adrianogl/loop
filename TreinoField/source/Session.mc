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
    var heartRate;
    var gpsReady;
    var stepStartMs;
    var stepStartDistance;
    var segment;
    var segmentStartDistance;
    var segMeters;
    var segSeconds;
    var segSlow;
    var segFast;
    var segResult;
    var window;
    var drift;
    var driftKey;
    var finalDrift;
    var bandMeters;
    var inBandMeters;
    var lastWork;

    function initialize(aServices) {
        services = aServices;
        window = new PaceWindow();
        drift = new Drift();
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
        heartRate = null;
        gpsReady = false;
        stepStartMs = 0;
        stepStartDistance = 0.0;
        segment = -1;
        segmentStartDistance = 0.0;
        window.reset();
        drift.stop();
        driftKey = null;
        finalDrift = null;
        bandMeters = 0.0;
        inBandMeters = 0.0;
        lastWork = null;
        clearSegments();
    }

    function setPlan(aPlan) {
        plan = aPlan;
        clearSegments();
        if (plan != null && workoutStarted) {
            pendingCheck = true;
            enterSegment();
        }
    }

    private function clearSegments() {
        var size = plan == null ? 0 : plan.ring.size();
        segMeters = new [size];
        segSeconds = new [size];
        segSlow = new [size];
        segFast = new [size];
        segResult = new [size];
        for (var i = 0; i < size; i++) {
            segMeters[i] = 0.0;
            segSeconds[i] = 0.0;
            segSlow[i] = 0.0;
            segFast[i] = 0.0;
        }
    }

    function onWorkoutStarted() {
        workoutStarted = true;
        mismatch = false;
        index = 0;
        segment = -1;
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
        enterSegment();
    }

    private function enterSegment() {
        if (!planActive() || index >= plan.size()) {
            return;
        }
        var ringIndex = plan.steps[index][StepPos.RING];
        if (ringIndex != segment) {
            segment = ringIndex;
            segmentStartDistance = distance;
        }
    }

    private function finishStep() {
        if (!planActive() || index >= plan.size()) {
            return;
        }
        var step = plan.steps[index];
        var seconds = stepSeconds();
        var meters = stepMeters();
        var band = currentBand();
        var ringIndex = step[StepPos.RING];
        if (ringIndex >= 0) {
            segMeters[ringIndex] += meters;
            segSeconds[ringIndex] += seconds;
            if (band != null) {
                segSlow[ringIndex] += meters * band[0];
                segFast[ringIndex] += meters * band[1];
            }
            var next = plan.step(index + 1);
            if (next == null || next[StepPos.RING] != ringIndex) {
                segResult[ringIndex] = segmentOnPace(ringIndex);
            }
        }
        if (step[StepPos.KIND] == StepKind.WORK) {
            lastWork = workResult(step, seconds, meters, band);
        }
    }

    private function workResult(step, seconds, meters, band) {
        if (step[StepPos.SECONDS] > 0) {
            var pace = Pace.average(seconds, meters);
            var delta = pace == null || band == null ? null : pace - Pace.middle(band);
            return [pace, delta, true];
        }
        var delta = band == null ? null : seconds - Pace.middle(band) * step[StepPos.METERS] / 1000.0;
        return [seconds, delta, false];
    }

    function segmentOnPace(ringIndex) {
        var meters = segMeters[ringIndex];
        if (meters < 1 || segSlow[ringIndex] <= 0) {
            return true;
        }
        var tolerance = plan.ring[ringIndex][0] == RingKind.WORK ? PaceRules.WORK_TOLERANCE_S : 0;
        var pace = Pace.average(segSeconds[ringIndex], meters);
        return Pace.state(pace, [segSlow[ringIndex] / meters, segFast[ringIndex] / meters], tolerance) == BandState.OK;
    }

    function update(aTimerMs, aDistance, aHeartRate, timerOn, aGpsReady) {
        stepInfo = services.nativeStep();
        heartRate = aHeartRate;
        gpsReady = aGpsReady;
        var newTimer = aTimerMs == null ? timerMs : aTimerMs;
        var newDistance = aDistance == null ? distance : aDistance.toFloat();
        var seconds = (newTimer - timerMs) / 1000.0;
        var meters = newDistance - distance;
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
        trackDrift(seconds, meters);
        trackBand(meters);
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

    private function trackDrift(seconds, meters) {
        var key = driftKeyNow();
        if (key != driftKey) {
            var previous = drift.active ? drift.value() : null;
            if (previous != null) {
                finalDrift = previous;
            }
            driftKey = key;
            beginDrift(key);
        }
        drift.add(seconds, meters, heartRate, isFlat());
    }

    private function driftKeyNow() {
        var current = screen();
        if (current == Screen.PLAN) {
            return segment;
        }
        if (current == Screen.NO_PLAN) {
            return DriftKeys.NATIVE + index;
        }
        if (current == Screen.FREE) {
            return DriftKeys.FREE;
        }
        return null;
    }

    private function beginDrift(key) {
        if (key == DriftKeys.FREE) {
            drift.begin(DriftRules.FREE_EXPECTED_S, DriftRules.EASY_LIMIT);
            return;
        }
        if (key != null && key >= DriftKeys.NATIVE) {
            var expected = nativeExpectedSeconds();
            if (expected != null && expected >= DriftRules.MIN_ETAPA_S) {
                drift.begin(expected, limitFor(currentBand()));
                return;
            }
            drift.stop();
            return;
        }
        if (key != null && key >= 0 && plan.driftEligible(key)) {
            drift.begin(plan.etapaSeconds[key], plan.driftLimit(key));
            return;
        }
        drift.stop();
    }

    private function limitFor(band) {
        if (band == null || band[0] - band[1] >= DriftRules.EASY_WIDTH_S) {
            return DriftRules.EASY_LIMIT;
        }
        return DriftRules.HARD_LIMIT;
    }

    private function nativeExpectedSeconds() {
        if (stepInfo == null || stepInfo[NativeStep.INTENSITY] != Intensity.ACTIVE || stepInfo[NativeStep.REP] > 0) {
            return null;
        }
        var value = stepInfo[NativeStep.DURATION_VALUE];
        if (value == null) {
            return null;
        }
        if (stepInfo[NativeStep.DURATION_TYPE] == NativeStep.TIME) {
            return Session.nativeSeconds(value);
        }
        if (stepInfo[NativeStep.DURATION_TYPE] == NativeStep.DISTANCE) {
            var meters = Session.nativeMeters(value);
            if (meters < DriftRules.NO_PLAN_MIN_METERS) {
                return null;
            }
            var band = currentBand();
            var pace = band == null ? PaceRules.FALLBACK : Pace.middle(band);
            return meters * pace / 1000.0;
        }
        return null;
    }

    private function isFlat() {
        if (screen() != Screen.PLAN) {
            return true;
        }
        var terrain = plan.steps[index][StepPos.TERRAIN];
        return terrain == Terrain.NONE || terrain == Terrain.FLAT;
    }

    private function trackBand(meters) {
        if (screen() != Screen.PLAN || mode() == Mode.REST) {
            return;
        }
        var band = currentBand();
        if (band == null) {
            return;
        }
        bandMeters += meters;
        if (Pace.state(displayPace(), band, 0) == BandState.OK) {
            inBandMeters += meters;
        }
    }

    function planActive() {
        return plan != null && !mismatch && workoutStarted;
    }

    function screen() {
        if (!started) {
            if (plan != null) {
                return Screen.WAITING;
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

    function currentStep() {
        return planActive() ? plan.step(index) : null;
    }

    function mode() {
        var current = screen();
        if (current == Screen.PLAN) {
            var kind = plan.kind(index);
            if (kind == StepKind.WORK || kind == StepKind.STRIDE) {
                return Mode.WORK;
            }
            return kind == StepKind.REST ? Mode.REST : Mode.STEADY;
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
        if (band == null) {
            band = plan.runBand(index);
        }
        return plan.withHeat(index, band, services.epoch());
    }

    function firstBand() {
        var band = nativeBand();
        if (band == null) {
            band = plan.runBand(0);
        }
        return plan.withHeat(0, band, services.epoch());
    }

    function bandFor(stepIndex) {
        return plan.withHeat(stepIndex, plan.runBand(stepIndex), services.epoch());
    }

    function stepSeconds() {
        return (timerMs - stepStartMs) / 1000.0;
    }

    function stepMeters() {
        return distance - stepStartDistance;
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

    function bandState() {
        var tolerance = 0;
        return Pace.state(displayPace(), currentBand(), tolerance);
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

    function segmentState(ringIndex) {
        if (segResult[ringIndex] != null) {
            return segResult[ringIndex] ? SegmentState.DONE_OK : SegmentState.DONE_OFF;
        }
        if (screen() != Screen.PLAN) {
            return SegmentState.FUTURE;
        }
        if (ringIndex == plan.steps[index][StepPos.RING]) {
            return SegmentState.CURRENT;
        }
        if (mode() == Mode.REST) {
            var next = plan.nextWork(index);
            if (next != null && plan.steps[next][StepPos.RING] == ringIndex) {
                return SegmentState.NEXT_REST;
            }
        }
        return SegmentState.FUTURE;
    }

    function segmentProgress() {
        if (segment < 0 || segment >= plan.ring.size()) {
            return 0.0;
        }
        var meters = plan.ring[segment][1];
        if (meters <= 0) {
            return 0.0;
        }
        var fraction = (distance - segmentStartDistance) / meters;
        return fraction < 0 ? 0.0 : (fraction > 1 ? 1.0 : fraction);
    }

    function driftAlert() {
        return drift.alert();
    }

    function driftValue() {
        var value = drift.active ? drift.value() : null;
        return value != null ? value : finalDrift;
    }

    function averagePace() {
        return Pace.average(timerMs / 1000.0, distance);
    }

    function worksOnPace() {
        var ok = 0;
        var count = 0;
        for (var r = 0; r < plan.ring.size(); r++) {
            if (plan.ring[r][0] == RingKind.WORK) {
                count += 1;
                if (segResult[r] == true) {
                    ok += 1;
                }
            }
        }
        return [ok, count];
    }
}
