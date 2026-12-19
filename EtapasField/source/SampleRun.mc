import Toybox.Lang;

(:debug)
module SampleRun {
    function run(day, label, total, steps, blocks) {
        return {
            RunKeys.VERSION => RunLimits.VERSION,
            RunKeys.DAY => day,
            RunKeys.LABEL => label,
            RunKeys.TOTAL => total,
            RunKeys.STEPS => steps,
            RunKeys.BLOCKS => blocks
        };
    }

    function longRun(day) {
        return run(day, "LONGÃO", 22000, [
            [0, 2000, 0, 377, 363, 0, 0, 0, 0, 0, 2],
            [1, 5000, 0, 352, 338, 1, 2, 0, 0, 0, 2],
            [1, 1000, 0, 369, 355, 1, 1, 0, 0, 0, 2],
            [1, 6000, 0, 352, 338, 1, 2, 0, 0, 0, 2],
            [1, 800, 0, 338, 324, 1, 3, 0, 0, 0, 2],
            [1, 5200, 0, 352, 338, 1, 2, 0, 0, 0, 2],
            [4, 2000, 0, 390, 370, 2, 0, 0, 0, 0, 2]
        ], [
            [0, 2000, 377, 363, 0, "Aquec. 2 km"],
            [1, 18000, 352, 338, 0, "Z2 18 km"],
            [4, 2000, 390, 370, 0, "Desaq. 2 km"]
        ]);
    }

    function intervals(day) {
        var steps = [[0, 2000, 0, 377, 363, 0, 0, 0, 0, 0, 1]];
        for (var i = 1; i <= 5; i++) {
            steps.add([2, 1000, 0, 238, 232, 1, 0, i, 5, 0, 5]);
            steps.add([3, 0, 90, 0, 0, 1, 0, 0, 0, 0, 1]);
        }
        steps.add([4, 2000, 0, 390, 370, 2, 0, 0, 0, 0, 1]);
        return run(day, "VO2", 9000, steps, [
            [0, 2000, 377, 363, 0, "Aquec. 2 km"],
            [2, 5000, 238, 232, 5, "5 × 1 km"],
            [4, 2000, 390, 370, 0, "Desaq. 2 km"]
        ]);
    }

    function blocks(day) {
        return run(day, "LIMIAR", 15200, [
            [0, 2000, 0, 377, 363, 0, 0, 0, 0, 0, 1],
            [1, 3000, 0, 262, 254, 1, 0, 0, 0, 0, 4],
            [3, 600, 0, 0, 0, 2, 0, 0, 0, 0, 1],
            [1, 3000, 0, 262, 254, 3, 0, 0, 0, 0, 4],
            [3, 600, 0, 0, 0, 4, 0, 0, 0, 0, 1],
            [1, 3000, 0, 262, 254, 5, 0, 0, 0, 0, 4],
            [4, 2000, 0, 390, 370, 6, 0, 0, 0, 0, 1]
        ], [
            [0, 2000, 377, 363, 0, "Aquec. 2 km"],
            [1, 3000, 262, 254, 0, "Limiar 3 km"],
            [3, 600, 0, 0, 0, "Trote 600 m"],
            [1, 3000, 262, 254, 0, "Limiar 3 km"],
            [3, 600, 0, 0, 0, "Trote 600 m"],
            [1, 3000, 262, 254, 0, "Limiar 3 km"],
            [4, 2000, 390, 370, 0, "Desaq. 2 km"]
        ]);
    }

    function series(day) {
        var steps = [[0, 3000, 0, 0, 0, 0, 0, 0, 0, 0, 1]];
        for (var i = 1; i <= 5; i++) {
            steps.add([1, 1000, 0, 255, 245, 1, 0, i, 5, 0, 4]);
            if (i < 5) {
                steps.add([3, 200, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
            }
        }
        steps.add([4, 2000, 0, 0, 0, 2, 0, 0, 0, 0, 1]);
        return run(day, "LIMIAR", 10800, steps, [
            [0, 3000, 0, 0, 0, "Aquec. 3 km"],
            [2, 5800, 255, 245, 5, "5 × 1 km"],
            [4, 2000, 0, 0, 0, "Desaq. 2 km"]
        ]);
    }

    function course(day) {
        return run(day, "LONGÃO", 18000, [
            [1, 6000, 0, 350, 330, 0, 0, 0, 0, 0, 2],
            [1, 2000, 0, 290, 280, 1, 2, 0, 0, 0, 3],
            [1, 1200, 0, 300, 290, 1, 1, 0, 0, 0, 3],
            [1, 4800, 0, 290, 280, 1, 2, 0, 0, 0, 3],
            [1, 4000, 0, 350, 330, 2, 0, 0, 0, 0, 2]
        ], [
            [1, 6000, 350, 330, 0, "Z2 6 km"],
            [1, 8000, 290, 280, 0, "Ritmo 8 km"],
            [1, 4000, 350, 330, 0, "Z2 4 km"]
        ]);
    }
}

(:debug)
class DemoServices {
    var stepInfo = null;
    var day;

    function initialize(aDay) {
        day = aDay;
    }

    function today() { return day; }
    function nativeStep() { return stepInfo; }
}

(:debug)
class DemoRunner {
    var session;
    var timer = 0;
    var meters = 0.0;

    function initialize(aSession) {
        session = aSession;
        session.update(timer, meters, null, true, true);
    }

    function runMeters(distance, pace) {
        var speed = 1000.0 / pace;
        var target = meters + distance;
        while (meters < target - 0.001) {
            var step = speed * DemoTick.SECONDS;
            if (meters + step > target) {
                step = target - meters;
            }
            timer += (step / speed * 1000).toNumber();
            meters += step;
            session.update(timer, meters, null, true, true);
        }
    }

    function next() {
        session.onStepComplete();
    }
}

(:debug)
module Demo {
    function session(scene, day) {
        if (scene == DemoScene.NONE) {
            return null;
        }
        var services = new DemoServices(day);
        var session = new Session(services);
        if (scene == DemoScene.NO_PLAN) {
            services.stepInfo = [Intensity.INTERVAL, NativeStep.DISTANCE, 100000, 1000.0 / 255, 1000.0 / 245, 3];
        } else {
            session.setPlan(RunPlan.parse(scene == DemoScene.COURSE ? SampleRun.course(day) : (scene == DemoScene.DONE ? SampleRun.blocks(day) : SampleRun.series(day)), day));
        }
        var runner = new DemoRunner(session);
        session.onWorkoutStarted();
        if (scene == DemoScene.SERIES) {
            series(runner);
        } else if (scene == DemoScene.COURSE) {
            course(runner);
        } else if (scene == DemoScene.NO_PLAN) {
            runner.runMeters(620, 250);
        } else {
            finish(runner);
        }
        return session;
    }

    function series(runner) {
        runner.runMeters(3000, 334);
        runner.next();
        runner.runMeters(1000, 250);
        runner.next();
        runner.runMeters(200, 400);
        runner.next();
        runner.runMeters(1000, 262);
        runner.next();
        runner.runMeters(200, 400);
        runner.next();
        runner.runMeters(360, 249);
    }

    function course(runner) {
        runner.runMeters(6000, 341);
        runner.next();
        runner.runMeters(2000, 288);
        runner.next();
        runner.runMeters(600, 292);
    }

    function finish(runner) {
        var plan = runner.session.plan;
        for (var i = 0; i < plan.size(); i++) {
            var meters = plan.steps[i][StepPos.METERS];
            runner.runMeters(meters > 0 ? meters : 300, plan.steps[i][StepPos.SLOW] > 0 ? plan.steps[i][StepPos.SLOW] - 4 : 330);
            runner.next();
        }
    }
}
