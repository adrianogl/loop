import Toybox.Lang;
import Toybox.Test;

(:test)
module SessionTests {
    function intervals() {
        return SampleRun.intervals(Fixture.DAY);
    }

    function single(steps, blocks) {
        return SampleRun.run(Fixture.DAY, "RODAGEM", 3000, steps, blocks);
    }

    function assertColumn(column, caption, value) {
        Test.assertEqual(column[0], caption);
        Test.assertEqual(column[1], value);
    }

    function assertLines(lines, expected) {
        Test.assertEqual(lines.size(), expected.size());
        for (var i = 0; i < expected.size(); i++) {
            Test.assertEqual(lines[i], expected[i]);
        }
    }

    function finish(runner) {
        runner.session.onStepComplete();
    }

    (:test)
    function waitsBeforeTheStartWithTheFirstStep(logger as Logger) as Boolean {
        var session = Fixture.session(SampleRun.longRun(Fixture.DAY));
        var runner = new FakeRunner(session, session.services);
        runner.idle();
        Test.assertEqual(session.screen(), Screen.WAITING);
        Test.assertEqual(Texts.total(session), "0,0 de 22 km");
        Test.assertEqual(Texts.currentName(session), "Aquec. 2 km");
        Test.assertEqual(Texts.gps(session), "Aguardando GPS");
        assertLines(Texts.next(session), ["Z2 18 km · 5:38–5:52", "Desaq. 2 km"]);
        Test.assert(Fixture.close(session.workoutProgress(), 0.0, 0.001));
        var band = session.currentBand();
        Test.assert(Fixture.close(band[0], 377.0, 0.01));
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
        assertColumn(Texts.rightColumn(session), "faltam", "380 m");
        assertLines(Texts.next(session), ["pausa 1:30", "Desaq. 2 km"]);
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
        var step = [3, 0, 90, 0, 0, 0, 0, 0, 0, 0, 1];
        Test.assert(Session.durationMatches(step, [Intensity.REST, NativeStep.TIME, 90, 0, 0, 0]));
        Test.assert(Session.durationMatches(step, [Intensity.REST, NativeStep.TIME, 90000, 0, 0, 0]));
        Test.assert(!Session.durationMatches(step, [Intensity.REST, NativeStep.DISTANCE, 90, 0, 0, 0]));
        return true;
    }

    (:test)
    function prefersTheNativeBand(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(intervals());
        var session = runner.session;
        finish(runner);
        runner.services.stepInfo = [Intensity.ACTIVE, NativeStep.DISTANCE, 1000, 4.0, 4.2, 1];
        runner.tick(4.1, 150);
        var band = session.currentBand();
        Test.assert(Fixture.close(band[0], 250.0, 0.01));
        Test.assert(Fixture.close(band[1], 1000.0 / 4.2, 0.01));
        runner.services.stepInfo = null;
        runner.tick(4.1, 150);
        band = session.currentBand();
        Test.assert(Fixture.close(band[0], 238.0, 0.01));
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
    function detalheDaSerie(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(intervals());
        var session = runner.session;
        runner.runMeters(2000, 3.0, 130);
        finish(runner);
        runWork(runner, 235);
        runner.run(30, 0.0, 140);
        assertColumn(Texts.leftColumn(session), "faltam", "1:00");
        assertColumn(Texts.rightColumn(session), "depois", "Tiro 2");
        assertLines(Texts.next(session), ["Desaq. 2 km · 6:10–6:30"]);
        Test.assertEqual(Texts.currentTarget(session), "Descanso");
        Test.assertEqual(Texts.compact(session), "5 × 1 km 1/5");
        runner.run(60, 0.0, 140);
        finish(runner);
        runner.runMeters(620, Fixture.speedFor(240), 168);
        Test.assertEqual(Texts.currentName(session), "5 × 1 km");
        Test.assertEqual(Texts.currentTarget(session), "3:52–3:58");
        assertColumn(Texts.rightColumn(session), "faltam", "380 m");
        assertColumn(Texts.leftColumn(session), "agora", "4:00");
        Test.assertEqual(Texts.compact(session), "5 × 1 km 2/5");
        Test.assert(Fixture.close(session.stepProgress(), 0.62, 0.001));
        return true;
    }

    function stridesAndSeries() {
        return SampleRun.run(Fixture.DAY, "VO2", 3000, [
            [2, 100, 0, 0, 0, 0, 0, 1, 1, 0, 5],
            [3, 100, 0, 0, 0, 0, 0, 0, 0, 0, 1],
            [2, 1000, 0, 238, 232, 1, 0, 1, 1, 0, 5],
            [3, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1],
            [4, 1800, 0, 390, 370, 2, 0, 0, 0, 0, 1]
        ], [
            [2, 200, 0, 0, 1, "4 × 100 m"],
            [2, 1000, 238, 232, 1, "5 × 1 km"],
            [4, 1800, 390, 370, 0, "Desaq. 2 km"]
        ]);
    }

    (:test)
    function descansoAntesDeOutraSerieMostraOBloco(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(stridesAndSeries());
        var session = runner.session;
        finish(runner);
        assertColumn(Texts.rightColumn(session), "depois", "Tiro 1");
        assertLines(Texts.next(session), ["5 × 1 km · 3:52–3:58", "Desaq. 2 km"]);
        finish(runner);
        assertLines(Texts.next(session), ["Descanso", "Desaq. 2 km"]);
        finish(runner);
        assertColumn(Texts.rightColumn(session), "depois", "Desaq. 2 km");
        Test.assertEqual(Texts.next(session).size(), 0);
        return true;
    }

    (:test)
    function anelContaAEtapaPorTempo(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(SampleRun.run(Fixture.DAY, "RODAGEM", 2000, [[1, 0, 600, 352, 338, 0, 0, 0, 0, 0, 2]], [[1, 0, 352, 338, 0, "Z2 10 min"]]));
        runner.runMeters(500, 3.0, 140);
        Test.assert(Fixture.close(runner.session.workoutProgress(), 0.25, 0.001));
        return true;
    }

    (:test)
    function troteDaSerieComDistancia(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(series(255, 245, jog()));
        var session = runner.session;
        runner.runMeters(1000, Fixture.speedFor(250), 165);
        finish(runner);
        runner.runMeters(150, Fixture.speedFor(400), 140);
        assertColumn(Texts.leftColumn(session), "faltam", "250 m");
        Test.assertEqual(Texts.currentTarget(session), "Trote");
        Test.assertEqual(Texts.total(session), "1,2 de 3 km");
        return true;
    }

    (:test)
    function detalheDoPercurso(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(SampleRun.longRun(Fixture.DAY));
        var session = runner.session;
        runner.runMeters(1500, Fixture.speedFor(370), 140);
        assertColumn(Texts.rightColumn(session), "faltam", "500 m");
        Test.assert(Fixture.close(session.workoutProgress(), 1500.0 / 22000, 0.001));
        runner.runMeters(500, Fixture.speedFor(370), 140);
        finish(runner);
        runner.runMeters(4700, Fixture.speedFor(345), 145);
        Test.assertEqual(Texts.currentName(session), "Z2 18 km");
        Test.assertEqual(Texts.currentTarget(session), "5:38–5:52");
        assertColumn(Texts.rightColumn(session), "plano", "300 m");
        runner.runMeters(300, Fixture.speedFor(345), 145);
        finish(runner);
        runner.runMeters(580, Fixture.speedFor(362), 150);
        assertColumn(Texts.rightColumn(session), "subida", "420 m");
        Test.assertEqual(Texts.currentTarget(session), "5:55–6:09");
        Test.assertEqual(Texts.compact(session), "Z2 18 km");
        return true;
    }

    (:test)
    function faltamDoBlocoSemPercurso(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(SampleRun.blocks(Fixture.DAY));
        var session = runner.session;
        runner.runMeters(2000, 3.0, 130);
        finish(runner);
        runner.runMeters(1800, Fixture.speedFor(258), 160);
        assertColumn(Texts.rightColumn(session), "faltam", "1,2 km");
        assertLines(Texts.next(session), ["Trote 600 m", "Limiar 3 km"]);
        Test.assertEqual(Texts.currentTarget(session), "4:14–4:22");
        runner.runMeters(1200, Fixture.speedFor(258), 160);
        finish(runner);
        Test.assertEqual(Texts.currentName(session), "Trote 600 m");
        Test.assertEqual(Texts.currentTarget(session), "livre");
        assertColumn(Texts.rightColumn(session), "faltam", "600 m");
        assertLines(Texts.next(session), ["Limiar 3 km · 4:14–4:22", "Trote 600 m"]);
        Test.assertEqual(Texts.donePace(session, 1), "4:18");
        Test.assert(Texts.donePace(session, 2) == null);
        return true;
    }

    (:test)
    function fimDoTreino(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(single([[1, 2000, 0, 352, 338, 0, 0, 0, 0, 0, 2], [4, 1000, 0, 390, 370, 1, 0, 0, 0, 0, 1]], [[1, 2000, 352, 338, 0, "Z2 2 km"], [4, 1000, 390, 370, 0, "Desaq. 1 km"]]));
        var session = runner.session;
        runner.runMeters(2000, Fixture.speedFor(345), 140);
        finish(runner);
        runner.runMeters(1000, Fixture.speedFor(400), 130);
        finish(runner);
        Test.assertEqual(session.screen(), Screen.DONE);
        Test.assertEqual(Texts.result(session), "3,0 km · 6:04");
        Test.assertEqual(Texts.compact(session), "Treino concluído");
        Test.assert(session.remaining() == null);
        Test.assertEqual(Texts.next(session).size(), 0);
        Test.assert(session.shownPace() == null);
        Test.assertEqual(session.mode(), Mode.STEADY);
        finish(runner);
        Test.assertEqual(session.screen(), Screen.DONE);
        return true;
    }

    (:test)
    function fallsBackToTheNativeStepWithoutPlan(logger as Logger) as Boolean {
        var session = Fixture.session(null);
        var runner = new FakeRunner(session, session.services);
        session.services.stepInfo = [Intensity.ACTIVE, NativeStep.DISTANCE, 1000, 4.1, 4.3, 3];
        runner.tick(0.0, null);
        session.onWorkoutStarted();
        runner.runMeters(620, 4.2, 160);
        Test.assertEqual(session.screen(), Screen.NO_PLAN);
        Test.assertEqual(session.mode(), Mode.WORK);
        Test.assertEqual(Texts.currentName(session), "Tiro 3");
        Test.assertEqual(Texts.currentTarget(session), "3:53–4:04");
        assertColumn(Texts.rightColumn(session), "faltam", "380 m");
        Test.assertEqual(Texts.next(session).size(), 0);
        Test.assert(Fixture.close(session.stepProgress(), 0.62, 0.001));
        Test.assert(Fixture.close(session.currentBand()[0], 1000.0 / 4.1, 0.01));
        return true;
    }

    (:test)
    function runsFreeWithoutWorkout(logger as Logger) as Boolean {
        var session = Fixture.session(SampleRun.longRun(Fixture.DAY));
        var runner = new FakeRunner(session, session.services);
        runner.run(100, 3.0, 140);
        Test.assertEqual(session.screen(), Screen.FREE);
        Test.assertEqual(Texts.currentName(session), "Corrida livre");
        Test.assert(Texts.currentTarget(session) == null);
        assertColumn(Texts.rightColumn(session), "feitos", "0,3 km");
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

    function series(slow, fast, rest) {
        var steps = [];
        for (var i = 1; i <= 3; i++) {
            steps.add([2, 1000, 0, slow, fast, 0, 0, i, 3, 0, 5]);
            if (i < 3) {
                steps.add(rest);
            }
        }
        steps.add([4, 1000, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
        return single(steps, [[2, 3800, slow, fast, 3, "3 × 1 km"], [4, 1000, 0, 0, 0, "Desaq. 1 km"]]);
    }

    function jog() {
        return [3, 400, 0, 0, 0, 0, 0, 0, 0, 0, 1];
    }

    (:test)
    function paceDoBlocoFeito(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(single([[0, 3000, 0, 0, 0, 0, 0, 0, 0, 0, 1], [4, 1000, 0, 0, 0, 1, 0, 0, 0, 0, 1]], [[0, 3000, 0, 0, 0, "Aquec. 3 km"], [4, 1000, 0, 0, 0, "Desaq. 1 km"]]));
        var session = runner.session;
        runner.runMeters(3000, Fixture.speedFor(334), 130);
        Test.assert(session.blockPace(0) == null);
        finish(runner);
        Test.assert(Fixture.close(session.blockPace(0), 334.0, 0.5));
        Test.assert(session.blockPace(1) == null);
        return true;
    }

    (:test)
    function serieContaSoOsTiros(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(series(255, 245, jog()));
        var session = runner.session;
        for (var i = 0; i < 3; i++) {
            runner.runMeters(1000, Fixture.speedFor(250), 165);
            finish(runner);
            if (i < 2) {
                runner.runMeters(400, Fixture.speedFor(400), 140);
                finish(runner);
            }
        }
        Test.assertEqual(session.currentBlock(), 1);
        Test.assert(Fixture.close(session.blockPace(0), 250.0, 0.5));
        var results = session.repResults(0);
        Test.assertEqual(results.size(), 3);
        for (var i = 0; i < 3; i++) {
            Test.assertEqual(results[i], RepState.ON_PACE);
        }
        return true;
    }

    (:test)
    function tiroForaDaFaixaFicaAmbar(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(series(255, 245, jog()));
        var session = runner.session;
        Test.assertEqual(session.repResults(0)[0], RepState.CURRENT);
        Test.assertEqual(session.repNumber(session.index), 1);
        runner.runMeters(1000, Fixture.speedFor(258), 165);
        finish(runner);
        var results = session.repResults(0);
        Test.assertEqual(results[0], RepState.OFF_PACE);
        Test.assertEqual(results[1], RepState.PENDING);
        runner.runMeters(400, Fixture.speedFor(400), 140);
        finish(runner);
        runner.runMeters(620, Fixture.speedFor(250), 165);
        results = session.repResults(0);
        Test.assertEqual(results[0], RepState.OFF_PACE);
        Test.assertEqual(results[1], RepState.CURRENT);
        Test.assertEqual(results[2], RepState.PENDING);
        Test.assertEqual(session.repNumber(session.index), 2);
        Test.assert(Fixture.close(session.stepRemaining(), 380.0, 0.5));
        return true;
    }

    (:test)
    function descansoParadoNaoEntraNoPace(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(series(255, 245, [3, 0, 90, 0, 0, 0, 0, 0, 0, 0, 1]));
        var session = runner.session;
        for (var i = 0; i < 3; i++) {
            runner.runMeters(1000, Fixture.speedFor(250), 165);
            finish(runner);
            if (i < 2) {
                runner.run(90, 1.0, 140);
                finish(runner);
            }
        }
        Test.assert(Fixture.close(session.blockPace(0), 250.0, 0.5));
        var paused = Fixture.startedRunner(single([
            [1, 1000, 0, 0, 0, 0, 0, 0, 0, 0, 2],
            [3, 0, 90, 0, 0, 1, 0, 0, 0, 0, 1],
            [1, 1000, 0, 0, 0, 2, 0, 0, 0, 0, 2]
        ], [[1, 1000, 0, 0, 0, "Z2 1 km"], [3, 0, 0, 0, 0, "Pausa 90 s"], [1, 1000, 0, 0, 0, "Z2 1 km"]]));
        var pausedSession = paused.session;
        paused.runMeters(1000, Fixture.speedFor(340), 140);
        finish(paused);
        paused.run(45, 0.0, 120);
        Test.assert(Fixture.close(pausedSession.blockProgress(), 0.5, 0.01));
        paused.run(45, 0.0, 120);
        finish(paused);
        Test.assertEqual(pausedSession.currentBlock(), 2);
        Test.assert(pausedSession.blockPace(1) == null);
        Test.assertEqual(pausedSession.repResults(1).size(), 0);
        Test.assert(Fixture.close(pausedSession.blockPace(0), 340.0, 0.5));
        return true;
    }

    (:test)
    function divergenciaAntesDeComecarNoSlotCompacto(logger as Logger) as Boolean {
        var session = Fixture.session(intervals());
        var runner = new FakeRunner(session, session.services);
        session.services.stepInfo = [Intensity.WARMUP, NativeStep.DISTANCE, 800, 3.0, 3.2, 0];
        session.onWorkoutStarted();
        runner.idle();
        Test.assert(session.mismatch);
        Test.assertEqual(session.currentBlock(), -1);
        Test.assertEqual(session.screen(), Screen.NO_PLAN);
        Test.assertEqual(Texts.compact(session), "Aquecimento");
        Test.assertEqual(Texts.currentName(session), "Aquecimento");
        Test.assertEqual(Texts.currentTarget(session), "5:13–5:33");
        return true;
    }

    (:test)
    function faltamDoBlocoSoNaMesmaUnidade(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(single([
            [1, 1000, 0, 0, 0, 0, 0, 0, 0, 0, 2],
            [1, 0, 60, 0, 0, 0, 0, 0, 0, 0, 2],
            [1, 500, 0, 0, 0, 0, 0, 0, 0, 0, 2]
        ], [[1, 1500, 0, 0, 0, "Z2 1,5 km"]]));
        var session = runner.session;
        runner.runMeters(400, Fixture.speedFor(340), 140);
        var left = session.blockRemaining();
        Test.assert(left[0]);
        Test.assert(Fixture.close(left[1], 1100.0, 0.5));
        finish(runner);
        runner.run(20, 3.0, 140);
        left = session.blockRemaining();
        Test.assert(!left[0]);
        Test.assert(Fixture.close(left[1], 40.0, 0.5));
        return true;
    }

    (:test)
    function serieDeLimiarComPassoContinuo(logger as Logger) as Boolean {
        var steps = [];
        for (var i = 1; i <= 3; i++) {
            steps.add([1, 2000, 0, 262, 254, 0, 0, i, 3, 0, 4]);
            if (i < 3) {
                steps.add([3, 0, 120, 0, 0, 0, 0, 0, 0, 0, 1]);
            }
        }
        steps.add([4, 1000, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
        var runner = Fixture.startedRunner(single(steps, [[2, 6000, 262, 254, 3, "3 × 2 km"], [4, 1000, 0, 0, 0, "Desaq. 1 km"]]));
        var session = runner.session;
        var results = session.repResults(0);
        Test.assertEqual(results.size(), 3);
        Test.assertEqual(results[0], RepState.CURRENT);
        Test.assertEqual(session.repNumber(session.index), 1);
        Test.assertEqual(session.mode(), Mode.WORK);
        runner.run(5, 6.0, 160);
        runner.run(55, 4.0, 160);
        Test.assert(Fixture.close(session.displayPace(), 240.0, 0.5));
        assertColumn(Texts.rightColumn(session), "faltam", "1,8 km");
        Test.assertEqual(Texts.compact(session), "3 × 2 km 1/3");
        runner.runMeters(1750, Fixture.speedFor(258), 165);
        finish(runner);
        Test.assertEqual(session.mode(), Mode.REST);
        runner.run(120, 1.0, 140);
        finish(runner);
        Test.assertEqual(session.repNumber(session.index), 2);
        Test.assertEqual(Texts.compact(session), "3 × 2 km 2/3");
        runner.runMeters(2000, Fixture.speedFor(250), 168);
        finish(runner);
        runner.run(120, 1.0, 140);
        finish(runner);
        Test.assertEqual(session.repNumber(session.index), 3);
        runner.runMeters(2000, Fixture.speedFor(250), 168);
        finish(runner);
        results = session.repResults(0);
        Test.assertEqual(results[0], RepState.ON_PACE);
        Test.assertEqual(results[1], RepState.OFF_PACE);
        Test.assertEqual(results[2], RepState.OFF_PACE);
        Test.assert(Fixture.close(session.blockPace(0), 251.9, 0.5));
        return true;
    }

    (:test)
    function tiroSemDistanciaFicaNoRitmo(logger as Logger) as Boolean {
        Test.assertEqual(Session.repState(240.0, 0.0, [255.0, 245.0]), RepState.ON_PACE);
        Test.assertEqual(Session.repState(240.0, 1000.0, [255.0, 245.0]), RepState.OFF_PACE);
        var runner = Fixture.startedRunner(series(255, 245, jog()));
        runner.run(240, 0.0, 165);
        finish(runner);
        Test.assertEqual(runner.session.repResults(0)[0], RepState.ON_PACE);
        return true;
    }

    (:test)
    function semFaixaNaoMarcaTiro(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(series(0, 0, jog()));
        var session = runner.session;
        runner.runMeters(1000, Fixture.speedFor(300), 165);
        finish(runner);
        Test.assertEqual(session.repResults(0)[0], RepState.ON_PACE);
        runner.runMeters(400, Fixture.speedFor(400), 140);
        finish(runner);
        runner.runMeters(1000, Fixture.speedFor(300), 165);
        finish(runner);
        runner.runMeters(400, Fixture.speedFor(400), 140);
        finish(runner);
        runner.runMeters(1000, Fixture.speedFor(300), 165);
        finish(runner);
        Test.assert(Fixture.close(session.blockPace(0), 300.0, 0.5));
        return true;
    }

    (:test)
    function trocaDeBlocoNoStepComplete(logger as Logger) as Boolean {
        Test.assertEqual(Fixture.session(null).currentBlock(), -1);
        var runner = Fixture.startedRunner(intervals());
        var session = runner.session;
        Test.assertEqual(session.currentBlock(), 0);
        runner.runMeters(1500, 3.0, 130);
        Test.assert(Fixture.close(session.blockProgress(), 0.75, 0.01));
        Test.assertEqual(session.currentBlock(), 0);
        finish(runner);
        Test.assertEqual(session.currentBlock(), 1);
        Test.assert(Fixture.close(session.blockProgress(), 0.0, 0.01));
        Test.assertEqual(session.repResults(1).size(), 5);
        Test.assert(Fixture.close(session.doneMeters(), 1500.0, 0.5));
        Test.assert(Fixture.close(session.remainingMeters(), 7000.0, 0.5));
        return true;
    }

    (:test)
    function fimDepoisDoUltimoPasso(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(single([[1, 2000, 0, 352, 338, 0, 0, 0, 0, 0, 2], [4, 1000, 0, 390, 370, 1, 0, 0, 0, 0, 1]], [[1, 2000, 352, 338, 0, "Z2 2 km"], [4, 1000, 390, 370, 0, "Desaq. 1 km"]]));
        var session = runner.session;
        runner.runMeters(2000, Fixture.speedFor(345), 140);
        finish(runner);
        runner.runMeters(1000, Fixture.speedFor(380), 130);
        Test.assert(!session.finished());
        Test.assert(session.blockPace(1) == null);
        finish(runner);
        Test.assert(session.finished());
        Test.assertEqual(session.currentBlock(), 1);
        Test.assert(Fixture.close(session.blockPace(1), 380.0, 0.5));
        Test.assert(Fixture.close(session.blockProgress(), 1.0, 0.001));
        Test.assert(Fixture.close(session.remainingMeters(), 0.0, 0.5));
        return true;
    }

    (:test)
    function faltamPeloPlanoComRelogioMedindoAMais(logger as Logger) as Boolean {
        var runner = Fixture.startedRunner(single([[1, 2000, 0, 352, 338, 0, 0, 0, 0, 0, 2], [4, 1000, 0, 390, 370, 1, 0, 0, 0, 0, 1]], [[1, 2000, 352, 338, 0, "Z2 2 km"], [4, 1000, 390, 370, 0, "Desaq. 1 km"]]));
        var session = runner.session;
        Test.assert(Fixture.close(session.remainingMeters(), 3000.0, 0.5));
        runner.runMeters(2060, Fixture.speedFor(345), 140);
        finish(runner);
        runner.runMeters(500, Fixture.speedFor(380), 130);
        Test.assert(Fixture.close(session.doneMeters(), 2560.0, 0.5));
        Test.assert(Fixture.close(session.remainingMeters(), 500.0, 0.5));
        runner.runMeters(530, Fixture.speedFor(380), 130);
        Test.assert(session.doneMeters() > 3000);
        Test.assert(Fixture.close(session.remainingMeters(), 0.0, 0.5));
        Test.assert(!session.finished());
        finish(runner);
        Test.assert(Fixture.close(session.remainingMeters(), 0.0, 0.001));
        return true;
    }
}
