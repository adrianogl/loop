import Toybox.Lang;
import Toybox.Test;

(:test)
module RunPlanTests {
    function longRun() {
        return SampleRun.longRun(Fixture.DAY);
    }

    function steadyBlocks(count) {
        var steps = [];
        var blocks = [];
        for (var i = 0; i < count; i++) {
            steps.add([1, 1000, 0, 352, 338, i, 0, 0, 0, 0, 2]);
            blocks.add([1, 1000, 352, 338, 0, "Z2 1 km"]);
        }
        return Fixture.plan(SampleRun.run(Fixture.DAY, "RODAGEM", count * 1000, steps, blocks));
    }

    function assertWindow(window, start, end) {
        Test.assertEqual(window[0], start);
        Test.assertEqual(window[1], end);
    }

    (:test)
    function parseV2(logger as Logger) as Boolean {
        var plan = Fixture.plan(longRun());
        Test.assert(plan != null);
        Test.assertEqual(plan.size(), 7);
        Test.assertEqual(plan.total, 22000);
        Test.assertEqual(plan.label, "LONGÃO");
        Test.assertEqual(plan.blockCount(), 3);
        Test.assertEqual(plan.block(1)[BlockPos.NAME], "Z2 18 km");
        Test.assertEqual(plan.block(1)[BlockPos.METERS], 18000);
        Test.assertEqual(plan.block(2)[BlockPos.KIND], BlockKind.COOLDOWN);
        Test.assertEqual(plan.blockOf(0), 0);
        Test.assertEqual(plan.blockOf(3), 1);
        Test.assertEqual(plan.blockOf(6), 2);
        var intervals = Fixture.plan(SampleRun.intervals(Fixture.DAY));
        Test.assert(intervals != null);
        Test.assertEqual(intervals.block(1)[BlockPos.REPS], 5);
        Test.assertEqual(intervals.blockOf(10), 1);
        Test.assert(Fixture.plan(SampleRun.blocks(Fixture.DAY)) != null);
        return true;
    }

    (:test)
    function rejeitaV1(logger as Logger) as Boolean {
        var raw = longRun();
        raw[RunKeys.VERSION] = 1;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw["ring"] = [[0, 2000]];
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw.remove(RunKeys.BLOCKS);
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.STEPS][1] = [1, 5000, 0, 352, 338, 1, 2, 0, 0, 1];
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.STEPS][1][StepPos.RESERVED] = 1;
        Test.assert(Fixture.plan(raw) == null);
        return true;
    }

    (:test)
    function rejeitaBlocoForaDoIntervalo(logger as Logger) as Boolean {
        var raw = longRun();
        raw[RunKeys.STEPS][1][StepPos.BLOCK] = 3;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.STEPS][1][StepPos.BLOCK] = -1;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.BLOCKS] = [];
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.BLOCKS][1][BlockPos.KIND] = 5;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.BLOCKS][1][BlockPos.NAME] = "Z2 18 km agor";
        Test.assert(Fixture.plan(raw) == null);
        raw[RunKeys.BLOCKS][1][BlockPos.NAME] = "Z2 18 km ago";
        Test.assert(Fixture.plan(raw) != null);
        raw[RunKeys.BLOCKS][1][BlockPos.NAME] = "";
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.BLOCKS][1][BlockPos.SLOW] = 100;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.BLOCKS][1] = [1, 18000, 352, 338, 0];
        Test.assert(Fixture.plan(raw) == null);
        Test.assert(steadyBlocks(RunLimits.MAX_BLOCKS) != null);
        Test.assert(steadyBlocks(RunLimits.MAX_BLOCKS + 1) == null);
        return true;
    }

    (:test)
    function janelaNoPrimeiroBloco(logger as Logger) as Boolean {
        assertWindow(steadyBlocks(6).window(0), 0, 4);
        return true;
    }

    (:test)
    function janelaNoMeio(logger as Logger) as Boolean {
        assertWindow(steadyBlocks(6).window(3), 2, 6);
        assertWindow(steadyBlocks(6).window(1), 0, 4);
        assertWindow(steadyBlocks(6).window(2), 1, 5);
        return true;
    }

    (:test)
    function janelaNoFim(logger as Logger) as Boolean {
        assertWindow(steadyBlocks(6).window(5), 2, 6);
        assertWindow(steadyBlocks(6).window(4), 2, 6);
        return true;
    }

    (:test)
    function janelaComPoucosBlocos(logger as Logger) as Boolean {
        assertWindow(steadyBlocks(3).window(1), 0, 3);
        assertWindow(steadyBlocks(3).window(0), 0, 3);
        assertWindow(steadyBlocks(1).window(0), 0, 1);
        return true;
    }

    (:test)
    function rejectsAnotherDayOrVersion(logger as Logger) as Boolean {
        Test.assert(RunPlan.parse(longRun(), "2026-12-03") == null);
        var raw = longRun();
        raw[RunKeys.VERSION] = 3;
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
        raw[RunKeys.STEPS][1][StepPos.METERS] = 50001;
        Test.assert(Fixture.plan(raw) == null);
        raw = longRun();
        raw[RunKeys.STEPS][1] = [1, 5000, 0, 352, 338, 1, 2, 0, 0];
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
        raw.remove(RunKeys.LABEL);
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
    function paginaDoFimEncostaNoUltimo(logger as Logger) as Boolean {
        var plan = Fixture.plan(SampleRun.blocks(Fixture.DAY));
        Test.assertEqual(plan.pageCount(), 2);
        var first = plan.page(0);
        Test.assertEqual(first[0], 0);
        Test.assertEqual(first[1], 4);
        var last = plan.page(1);
        Test.assertEqual(last[0], 3);
        Test.assertEqual(last[1], 7);
        var short = Fixture.plan(longRun());
        Test.assertEqual(short.pageCount(), 1);
        Test.assertEqual(short.page(0)[1], 3);
        return true;
    }

    (:test)
    function rejectsTooManySteps(logger as Logger) as Boolean {
        var raw = longRun();
        var steps = [];
        for (var i = 0; i < RunLimits.MAX_STEPS + 1; i++) {
            steps.add([1, 100, 0, 352, 338, 1, 0, 0, 0, 0, 2]);
        }
        raw[RunKeys.STEPS] = steps;
        Test.assert(Fixture.plan(raw) == null);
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
        return true;
    }

    (:test)
    function formatsPaceAndDistance(logger as Logger) as Boolean {
        Test.assertEqual(Format.pace(343.4), "5:43");
        Test.assertEqual(Format.pace(null), "-:--");
        Test.assertEqual(Format.distance(380), "380 m");
        Test.assertEqual(Format.distance(1200), "1,2 km");
        Test.assertEqual(Format.distance(1000), "1 km");
        Test.assertEqual(Format.distance(996), "1 km");
        Test.assertEqual(Format.seconds(59.6), "60 s");
        Test.assertEqual(Format.tenths(14240), "14,2");
        Test.assertEqual(Format.km(22000), "22");
        Test.assertEqual(Format.band(238, 232), "3:52–3:58");
        Test.assertEqual(Texts.target(0, 0), "livre");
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
