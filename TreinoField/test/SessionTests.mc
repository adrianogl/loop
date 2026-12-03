import Toybox.Lang;
import Toybox.Test;

(:test)
module SessionTests {
    function intervals() {
        return SampleRun.intervals(Fixture.DAY, Fixture.EPOCH);
    }

    function single(steps, ring) {
        return {
            RunKeys.VERSION => 1,
            RunKeys.DAY => Fixture.DAY,
            RunKeys.TOTAL => 7000,
            RunKeys.STEPS => steps,
            RunKeys.RING => ring,
            RunKeys.HEAT => []
        };
    }

    function finish(runner) {
        runner.session.onStepComplete();
    }

    (:test)
    function waitsBeforeTheStartWithTheFirstStep(logger as Logger) as Boolean {
        var session = Fixture.session(SampleRun.longRun(Fixture.DAY, Fixture.EPOCH));
        var runner = new FakeRunner(session, session.services);
        runner.idle();
        Test.assertEqual(session.screen(), Screen.WAITING);
        Test.assertEqual(Texts.top(session), "AQUECIMENTO · 2 KM");
        Test.assertEqual(Texts.bottom(session)[0], "AGUARDANDO GPS");
        var band = session.currentBand();
        Test.assert(Fixture.close(band[0], 377.0, 0.01));
        Test.assertEqual(Screens.ringModel(session)[1][0], Palette.RING_OFF);
        return true;
    }

    (:test)
    function advancesOneStepPerCompletion(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(intervals());
        var session = runner.session;
        Test.assertEqual(session.screen(), Screen.PLAN);
        Test.assertEqual(session.mode(), Mode.STEADY);
        finish(runner);
        Test.assertEqual(session.index, 1);
        Test.assertEqual(session.mode(), Mode.WORK);
        runner.runMeters(620, 4.2, 160);
        Test.assertEqual(Texts.top(session), "TIRO 1/5 · FALTAM 380 M");
        finish(runner);
        Test.assertEqual(session.mode(), Mode.REST);
        for (var i = 2; i < session.plan.size(); i++) {
            finish(runner);
        }
        Test.assertEqual(session.screen(), Screen.DONE);
        return true;
    }

    (:test)
    function checksTheNativeDuration(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(intervals());
        var services = runner.services;
        var session = runner.session;
        services.stepInfo = [Intensity.WARMUP, NativeStep.DISTANCE, 200000, 3.0, 3.2, 0];
        runner.tick(3.0, 120);
        Test.assertEqual(session.screen(), Screen.PLAN);
        services.stepInfo = [Intensity.ACTIVE, NativeStep.DISTANCE, 800, 4.1, 4.3, 0];
        finish(runner);
        runner.tick(3.0, 120);
        Test.assert(session.mismatch);
        Test.assertEqual(session.screen(), Screen.NO_PLAN);
        return true;
    }

    (:test)
    function acceptsTimedStepsInMilliseconds(logger as Logger) as Boolean {
        var step = [3, 0, 90, 0, 0, -1, 0, 0, 0, 0];
        Test.assert(Session.durationMatches(step, [Intensity.REST, NativeStep.TIME, 90, 0, 0, 0]));
        Test.assert(Session.durationMatches(step, [Intensity.REST, NativeStep.TIME, 90000, 0, 0, 0]));
        Test.assert(!Session.durationMatches(step, [Intensity.REST, NativeStep.DISTANCE, 90, 0, 0, 0]));
        return true;
    }

    (:test)
    function prefersTheNativeBandAndAddsHeat(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(intervals());
        var session = runner.session;
        finish(runner);
        runner.services.now = Fixture.EPOCH + 3600;
        runner.services.stepInfo = [Intensity.ACTIVE, NativeStep.DISTANCE, 1000, 4.0, 4.2, 1];
        runner.tick(4.1, 150);
        var band = session.currentBand();
        Test.assert(Fixture.close(band[0], 254.0, 0.01));
        Test.assert(Fixture.close(band[1], 1000.0 / 4.2 + 4, 0.01));
        runner.services.stepInfo = null;
        runner.tick(4.1, 150);
        band = session.currentBand();
        Test.assert(Fixture.close(band[0], 242.0, 0.01));
        return true;
    }

    (:test)
    function averagesTheWorkFromItsStart(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(intervals());
        var session = runner.session;
        runner.runMeters(2000, 3.0, 130);
        finish(runner);
        runner.run(5, 6.0, 150);
        runner.run(55, 4.0, 160);
        Test.assert(Fixture.close(session.displayPace(), 60000.0 / 250, 0.5));
        return true;
    }

    function runWork(runner, pace) {
        runner.runMeters(1000, Fixture.speedFor(pace), 165);
        finish(runner);
    }

    function restAndNext(runner) {
        runner.run(90, 0.0, 140);
        finish(runner);
    }

    (:test)
    function colorsTheWorkSegments(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(intervals());
        var session = runner.session;
        runner.runMeters(2000, 3.0, 130);
        finish(runner);
        runWork(runner, 235);
        restAndNext(runner);
        runWork(runner, 245);
        Test.assertEqual(session.mode(), Mode.REST);
        Test.assertEqual(Texts.top(session), "DESCANSO · PRÓXIMO 3/5");
        Test.assertEqual(Texts.restNext(session), "PRÓXIMO 1 KM · 3:58–3:52");
        Test.assertEqual(Texts.lastWork(session), "ÚLTIMO 4:05 · +10 S");
        Test.assertEqual(Texts.restNextValue(session), "1 KM · 3:58–3:52");
        Test.assertEqual(Texts.splitTop(Texts.top(session))[0], "DESCANSO");
        Test.assertEqual(Texts.splitTop(Texts.top(session))[1], "PRÓXIMO 3/5");
        Test.assertEqual(session.segmentState(2), SegmentState.NEXT_REST);
        restAndNext(runner);
        runner.runMeters(620, Fixture.speedFor(240), 168);
        Test.assertEqual(Texts.top(session), "TIRO 3/5 · FALTAM 380 M");
        Test.assertEqual(Texts.bottom(session)[0], "ÚLTIMO 4:05 · +10 S");
        Test.assertEqual(Texts.splitBottom(Texts.bottom(session)[0])[0], "ÚLTIMO");
        Test.assertEqual(Texts.splitBottom(Texts.bottom(session)[0])[1], "4:05 · +10 S");
        var model = Screens.ringModel(session);
        Test.assertEqual(model[1][0], Palette.LIME);
        Test.assertEqual(model[1][1], Palette.YELLOW);
        Test.assertEqual(model[1][2], Palette.LIME_DIM);
        Test.assertEqual(model[1][3], Palette.RING_OFF);
        Test.assertEqual(model[2], 2);
        Test.assert(Fixture.close(model[3], 0.62, 0.01));
        runner.runMeters(380, Fixture.speedFor(240), 168);
        finish(runner);
        Test.assertEqual(session.segmentState(2), SegmentState.DONE_OK);
        restAndNext(runner);
        runWork(runner, 236);
        restAndNext(runner);
        runWork(runner, 233);
        restAndNext(runner);
        runner.runMeters(2000, 3.0, 130);
        finish(runner);
        Test.assertEqual(session.screen(), Screen.DONE);
        Test.assertEqual(Texts.doneLine(session), "4 DE 5 TIROS NA FAIXA");
        return true;
    }

    (:test)
    function showsTheNextCourseStretch(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(SampleRun.longRun(Fixture.DAY, Fixture.EPOCH));
        var session = runner.session;
        var speed = Fixture.speedFor(345);
        runner.runMeters(1500, Fixture.speedFor(370), 140);
        Test.assertEqual(Texts.bottom(session)[0], "DEPOIS: LONGÃO · 5:45");
        Test.assertEqual(Texts.splitBottom(Texts.bottom(session)[0])[0], "DEPOIS");
        Test.assertEqual(Texts.splitBottom(Texts.bottom(session)[0])[1], "LONGÃO · 5:45");
        runner.runMeters(500, Fixture.speedFor(370), 140);
        finish(runner);
        runner.runMeters(4700, speed, 145);
        Test.assertEqual(Texts.top(session), "LONGÃO · 6,7 / 22 KM");
        Test.assertEqual(Texts.bottom(session)[0], "SUBIDA EM 300 M · 6:02");
        Test.assert(Texts.splitBottom(Texts.bottom(session)[0])[0] == null);
        Test.assertEqual(Texts.splitTop(Texts.top(session))[1], "6,7 / 22 KM");
        Test.assertEqual(session.bandState(), BandState.OK);
        runner.runMeters(300, speed, 145);
        finish(runner);
        runner.runMeters(580, Fixture.speedFor(362), 150);
        Test.assertEqual(Texts.top(session), "SUBIDA · FALTAM 420 M");
        Test.assertEqual(Texts.bottom(session)[0], "DEPOIS: PLANO · 5:45");
        Test.assertEqual(session.segmentState(0), SegmentState.DONE_OK);
        Test.assertEqual(session.segmentState(1), SegmentState.CURRENT);
        return true;
    }

    (:test)
    function warnsWhenRunningTooFastOrTooSlow(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(SampleRun.longRun(Fixture.DAY, Fixture.EPOCH));
        var session = runner.session;
        runner.run(60, Fixture.speedFor(340), 140);
        Test.assertEqual(session.bandState(), BandState.FAST);
        runner.run(60, Fixture.speedFor(400), 140);
        Test.assertEqual(session.bandState(), BandState.SLOW);
        return true;
    }

    (:test)
    function namesBlocksAndTheJogAfter(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(SampleRun.blocks(Fixture.DAY, Fixture.EPOCH));
        var session = runner.session;
        runner.runMeters(2000, 3.0, 130);
        finish(runner);
        runner.runMeters(1800, Fixture.speedFor(258), 160);
        Test.assertEqual(Texts.top(session), "BLOCO 1/3 · FALTAM 1,2 KM");
        Test.assertEqual(Texts.bottom(session)[0], "DEPOIS: TROTE 600 M");
        runner.runMeters(1200, Fixture.speedFor(258), 160);
        finish(runner);
        Test.assertEqual(Texts.top(session), "TROTE · FALTAM 600 M");
        runner.runMeters(600, 2.5, 150);
        finish(runner);
        Test.assertEqual(Texts.top(session), "BLOCO 2/3 · FALTAM 3 KM");
        Test.assertEqual(Screens.ringModel(session)[1][2], Palette.GRAY);
        return true;
    }

    (:test)
    function alertsDriftAboveTheEasyLimit(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(single([[1, 6000, 0, 352, 338, 0, 0, 0, 0, 0], [4, 1000, 0, 390, 370, 1, 0, 0, 0, 0]], [[0, 6000], [0, 1000]]));
        var session = runner.session;
        var speed = Fixture.speedFor(345);
        runner.run(690, speed, 140);
        Test.assert(session.drift.value() == null);
        runner.run(100, speed, 150);
        Test.assertEqual(Texts.bottom(session)[0], "DEPOIS: DESAQUECIMENTO");
        runner.run(60, speed, 150);
        Test.assert(Fixture.close(session.drift.value(), 150.0 / 140 * 100 - 100, 0.1));
        Test.assertEqual(Texts.bottom(session)[0], "DERIVA 7% · ALIVIE");
        Test.assertEqual(Texts.bottom(session)[1], Palette.YELLOW);
        return true;
    }

    (:test)
    function usesTheHardLimitForNarrowBands(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(single([[1, 6000, 0, 262, 254, 0, 0, 0, 0, 0]], [[0, 6000]]));
        var session = runner.session;
        var speed = Fixture.speedFor(258);
        runner.run(516, speed, 160);
        runner.run(200, speed, 171);
        Test.assert(session.drift.value() > 6);
        Test.assert(!session.driftAlert());
        runner.run(400, speed, 180);
        Test.assert(session.driftAlert());
        return true;
    }

    (:test)
    function usesTheZoneLimitBeforeTheBandWidth(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(single([[1, 6000, 0, 352, 338, 0, 0, 0, 0, 0, 4]], [[0, 6000]]));
        var session = runner.session;
        var speed = Fixture.speedFor(345);
        runner.run(690, speed, 140);
        runner.run(200, speed, 150);
        Test.assert(session.drift.value() > 5);
        Test.assert(!session.driftAlert());
        return true;
    }

    (:test)
    function skipsDriftOnClimbsAndShortEtapas(logger as Logger) as Boolean {
        var climb = Fixture.startedRunner(single([[1, 6000, 0, 352, 338, 0, 1, 0, 0, 0]], [[0, 6000]]));
        climb.run(1200, Fixture.speedFor(345), 150);
        Test.assert(climb.session.drift.value() == null);
        var short = Fixture.startedRunner(single([[1, 2000, 0, 352, 338, 0, 0, 0, 0, 0]], [[0, 2000]]));
        short.run(600, Fixture.speedFor(345), 150);
        Test.assert(!short.session.drift.active);
        return true;
    }

    (:test)
    function summarizesKilometersInTheBand(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(single([[1, 2000, 0, 352, 338, 0, 0, 0, 0, 0], [4, 1000, 0, 390, 370, 1, 0, 0, 0, 0]], [[0, 2000], [0, 1000]]));
        var session = runner.session;
        runner.runMeters(2000, Fixture.speedFor(345), 140);
        finish(runner);
        runner.runMeters(1000, Fixture.speedFor(400), 130);
        finish(runner);
        Test.assertEqual(session.screen(), Screen.DONE);
        Test.assertEqual(Texts.top(session), "FIM · 3,0 KM");
        Test.assertEqual(Texts.doneLine(session), "2 DE 3 KM NA FAIXA");
        Test.assertEqual(Screens.ringModel(session)[1][1], Palette.YELLOW);
        return true;
    }

    (:test)
    function fallsBackToTheNativeStepWithoutPlan(logger as Logger) as Boolean {
        var session = Fixture.session(null);
        var runner = new FakeRunner(session, session.services);
        session.services.now = Fixture.EPOCH + 7200;
        session.services.stepInfo = [Intensity.ACTIVE, NativeStep.DISTANCE, 1000, 4.1, 4.3, 3];
        runner.tick(0.0, null);
        session.onWorkoutStarted();
        runner.runMeters(620, 4.2, 160);
        Test.assertEqual(session.screen(), Screen.NO_PLAN);
        Test.assertEqual(session.mode(), Mode.WORK);
        Test.assertEqual(Texts.top(session), "TIRO 3 · FALTAM 380 M");
        Test.assertEqual(Texts.bottom(session)[0], "SEM PLANO DO APP");
        Test.assert(Fixture.close(session.currentBand()[0], 1000.0 / 4.1, 0.01));
        return true;
    }

    (:test)
    function runsFreeWithoutWorkout(logger as Logger) as Boolean {
        var session = Fixture.session(SampleRun.longRun(Fixture.DAY, Fixture.EPOCH));
        var runner = new FakeRunner(session, session.services);
        runner.run(100, 3.0, 140);
        Test.assertEqual(session.screen(), Screen.FREE);
        Test.assertEqual(Texts.top(session), "CORRIDA LIVRE · 0,3 KM");
        Test.assertEqual(Texts.bottom(session)[0], "SEM TREINO DO APP");
        Test.assert(session.currentBand() == null);
        return true;
    }

    (:test)
    function resetsForTheNextActivity(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(intervals());
        var session = runner.session;
        finish(runner);
        session.reset();
        Test.assertEqual(session.index, 0);
        Test.assert(!session.workoutStarted);
        Test.assert(session.plan != null);
        return true;
    }
}
