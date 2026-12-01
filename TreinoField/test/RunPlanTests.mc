import Toybox.Lang;
import Toybox.Test;

(:test)
module RunPlanTests {
    function longRun() {
        return SampleRun.longRun(Fixture.DAY, Fixture.EPOCH);
    }

    (:test)
    function parsesTheSampleRuns(logger as Logger) as Boolean {
        var plan = Fixture.plan(longRun());
        Test.assert(plan != null);
        Test.assertEqual(plan.size(), 7);
        Test.assertEqual(plan.total, 22000);
        Test.assertEqual(plan.ring.size(), 3);
        Test.assert(Fixture.plan(SampleRun.intervals(Fixture.DAY, Fixture.EPOCH)) != null);
        Test.assert(Fixture.plan(SampleRun.blocks(Fixture.DAY, Fixture.EPOCH)) != null);
        return true;
    }

    (:test)
    function rejectsAnotherDayOrVersion(logger as Logger) as Boolean {
        Test.assert(RunPlan.parse(longRun(), "2026-12-03") == null);
        var raw = longRun();
        raw[RunKeys.VERSION] = 2;
        Test.assert(Fixture.plan(raw) == null);
        Test.assert(Fixture.plan(null) == null);
        Test.assert(Fixture.plan("run") == null);
        return true;
    }

    (:test)
    function rejectsValuesOutsideTheContract(logger as Logger) as Boolean {
        var raw = longRun();
        raw[RunKeys.STEPS][1][StepPos.SLOW] = 100;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.STEPS][1][StepPos.RING] = 3;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.STEPS][1][StepPos.METERS] = 50001;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.STEPS][1] = [1, 5000, 0, 352, 338, 1, 2, 0, 0];
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.HEAT][1][1] = 61;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.RING].add([3, 100]);
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.STEPS] = [];
        Test.assert(Fixture.plan(raw) == null);
        return true;
    }

    (:test)
    function rejectsBadLabelOrZone(logger as Logger) as Boolean {
        var raw = longRun();
        raw[RunKeys.LABEL] = "REGENERATIVO12";
        Test.assert(Fixture.plan(raw) != null);
        raw[RunKeys.LABEL] = "REGENERATIVO123";
        Test.assert(Fixture.plan(raw) == null);
        raw[RunKeys.LABEL] = "LIMIAR\nX";
        Test.assert(Fixture.plan(raw) == null);
        raw[RunKeys.LABEL] = 7;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.STEPS][1][StepPos.ZONE] = 6;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.STEPS][1][StepPos.ZONE] = -1;
        Test.assert(Fixture.plan(raw) == null);
        return true;
    }

    (:test)
    function acceptsTheV1FormatWithoutLabelAndZone(logger as Logger) as Boolean {
        var raw = longRun();
        raw.remove(RunKeys.LABEL);
        var steps = raw[RunKeys.STEPS];
        for (var i = 0; i < steps.size(); i++) {
            steps[i] = steps[i].slice(0, StepPos.SIZE_V1);
        }
        var plan = Fixture.plan(raw);
        Test.assert(plan != null);
        Test.assert(plan.label == null);
        Test.assertEqual(Texts.stepName(plan, 1), "TREINO");
        Test.assertEqual(plan.zone(1), 0);
        Test.assertEqual(plan.driftLimit(1), DriftRules.EASY_LIMIT);
        return true;
    }

    (:test)
    function usesTheLabelAsTheSteadyName(logger as Logger) as Boolean {
        Test.assertEqual(Texts.stepName(Fixture.plan(longRun()), 1), "LONGÃO");
        var raw = longRun();
        raw[RunKeys.LABEL] = "PROGRESSIVO";
        Test.assertEqual(Texts.stepName(Fixture.plan(raw), 1), "PROGRESSIVO");
        Test.assertEqual(Texts.stepName(Fixture.plan(raw), 0), "AQUECIMENTO");
        return true;
    }

    (:test)
    function zoneDecidesTheDriftLimit(logger as Logger) as Boolean {
        var raw = longRun();
        var steps = raw[RunKeys.STEPS];
        for (var i = 1; i <= 5; i++) {
            steps[i][StepPos.ZONE] = 3;
        }
        Test.assertEqual(Fixture.plan(raw).driftLimit(1), DriftRules.HARD_LIMIT);
        var blocks = SampleRun.blocks(Fixture.DAY, Fixture.EPOCH);
        blocks[RunKeys.STEPS][1][StepPos.ZONE] = 2;
        Test.assertEqual(Fixture.plan(blocks).driftLimit(1), DriftRules.EASY_LIMIT);
        blocks[RunKeys.STEPS][1][StepPos.ZONE] = 0;
        Test.assertEqual(Fixture.plan(blocks).driftLimit(1), DriftRules.HARD_LIMIT);
        return true;
    }

    (:test)
    function rejectsTooManySteps(logger as Logger) as Boolean {
        var raw = longRun();
        var steps = [];
        for (var i = 0; i < RunLimits.MAX_STEPS + 1; i++) {
            steps.add([1, 100, 0, 352, 338, -1, 0, 0, 0, 0]);
        }
        raw[RunKeys.STEPS] = steps;
        Test.assert(Fixture.plan(raw) == null);
        return true;
    }

    (:test)
    function acceptsMissingHeat(logger as Logger) as Boolean {
        var raw = longRun();
        raw.remove(RunKeys.HEAT);
        var plan = Fixture.plan(raw);
        Test.assert(plan != null);
        Test.assert(Fixture.close(plan.heatDelta(Fixture.EPOCH + 5000), 0.0, 0.001));
        return true;
    }

    (:test)
    function interpolatesHeatByHour(logger as Logger) as Boolean {
        var plan = Fixture.plan(longRun());
        Test.assert(Fixture.close(plan.heatDelta(Fixture.EPOCH - 600), 0.0, 0.001));
        Test.assert(Fixture.close(plan.heatDelta(Fixture.EPOCH + 1800), 2.0, 0.001));
        Test.assert(Fixture.close(plan.heatDelta(Fixture.EPOCH + 5400), 6.5, 0.001));
        Test.assert(Fixture.close(plan.heatDelta(Fixture.EPOCH + 20000), 9.0, 0.001));
        return true;
    }

    (:test)
    function heatShiftsOnlyMarkedSteps(logger as Logger) as Boolean {
        var plan = Fixture.plan(longRun());
        var epoch = Fixture.EPOCH + 3600;
        var heated = plan.withHeat(1, plan.runBand(1), epoch);
        Test.assert(Fixture.close(heated[0], 356.0, 0.001));
        Test.assert(Fixture.close(heated[1], 342.0, 0.001));
        var cool = plan.withHeat(6, plan.runBand(6), epoch);
        Test.assert(Fixture.close(cool[0], 390.0, 0.001));
        return true;
    }

    (:test)
    function countsBlocksAndDriftEtapas(logger as Logger) as Boolean {
        var blocks = Fixture.plan(SampleRun.blocks(Fixture.DAY, Fixture.EPOCH));
        Test.assertEqual(blocks.blockCount, 3);
        Test.assertEqual(blocks.blocks[3], 2);
        Test.assertEqual(blocks.driftLimit(1), DriftRules.HARD_LIMIT);
        var long = Fixture.plan(longRun());
        Test.assertEqual(long.blockCount, 0);
        Test.assert(long.driftEligible(1));
        Test.assert(!long.driftEligible(0));
        Test.assertEqual(long.driftLimit(1), DriftRules.EASY_LIMIT);
        Test.assert(Fixture.close(long.etapaSeconds[1], 6215.8, 0.01));
        return true;
    }

    (:test)
    function convertsSpeedAndPace(logger as Logger) as Boolean {
        Test.assert(Fixture.close(Pace.fromSpeed(4.0), 250.0, 0.001));
        Test.assert(Fixture.close(Pace.toSpeed(250), 4.0, 0.001));
        Test.assert(Pace.fromSpeed(0) == null);
        var band = Pace.fromSpeeds(3.448, 3.289);
        Test.assert(Fixture.close(band[0], 304.04, 0.01));
        Test.assert(Fixture.close(band[1], 290.02, 0.01));
        Test.assert(Pace.fromSpeeds(0, 0) == null);
        return true;
    }

    (:test)
    function classifiesThePace(logger as Logger) as Boolean {
        var band = [352.0, 338.0];
        Test.assertEqual(Pace.state(345.0, band, 0), BandState.OK);
        Test.assertEqual(Pace.state(330.0, band, 0), BandState.FAST);
        Test.assertEqual(Pace.state(360.0, band, 0), BandState.SLOW);
        Test.assertEqual(Pace.state(354.0, band, 3), BandState.OK);
        Test.assertEqual(Pace.state(null, band, 0), BandState.WAIT);
        Test.assertEqual(Texts.word(BandState.FAST), "SEGURA");
        Test.assertEqual(Texts.word(BandState.SLOW), "SOLTA");
        return true;
    }

    (:test)
    function formatsPaceAndDistance(logger as Logger) as Boolean {
        Test.assertEqual(Format.pace(343.4), "5:43");
        Test.assertEqual(Format.pace(null), "-:--");
        Test.assertEqual(Format.distance(380), "380 M");
        Test.assertEqual(Format.distance(1200), "1,2 KM");
        Test.assertEqual(Format.distance(1000), "1 KM");
        Test.assertEqual(Format.tenths(14240), "14,2");
        Test.assertEqual(Format.km(22000), "22");
        Test.assertEqual(Format.signedSeconds(1.2), "+1 S");
        Test.assertEqual(Format.signedSeconds(-0.8), "−1 S");
        Test.assertEqual(Format.band(238, 232), "3:58–3:52");
        return true;
    }

    (:test)
    function averagesTheLastThirtySeconds(logger as Logger) as Boolean {
        var window = new PaceWindow();
        for (var t = 0; t <= 60; t++) {
            window.add(t * 1000, t < 30 ? t * 2.0 : 60.0 + (t - 30) * 4.0);
        }
        Test.assert(Fixture.close(window.pace(), 250.0, 0.01));
        var stopped = new PaceWindow();
        for (var t = 0; t <= 40; t++) {
            stopped.add(t * 1000, 5.0);
        }
        Test.assert(stopped.pace() == null);
        return true;
    }
}
