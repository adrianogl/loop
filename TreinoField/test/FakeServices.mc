import Toybox.Lang;

(:test)
class FakeServices {
    var stepInfo = null;
    var now = 1796256000;
    var day = "2026-12-02";

    function epoch() { return now; }
    function today() { return day; }
    function nativeStep() { return stepInfo; }
}

(:test)
class FakeRunner {
    var session;
    var services;
    var timer = 0;
    var meters = 0.0;

    function initialize(aSession, aServices) {
        session = aSession;
        services = aServices;
    }

    function tick(speed, hr) {
        timer += 1000;
        meters += speed;
        session.update(timer, meters, hr, true, true);
    }

    function run(seconds, speed, hr) {
        for (var i = 0; i < seconds; i++) {
            tick(speed, hr);
        }
    }

    function runMeters(distance, speed, hr) {
        var target = meters + distance;
        while (meters + speed <= target + 0.001) {
            tick(speed, hr);
        }
        if (target - meters > 0.001) {
            timer += ((target - meters) / speed * 1000).toNumber();
            meters = target;
            session.update(timer, meters, hr, true, true);
        }
    }

    function idle() {
        session.update(timer, meters, null, false, false);
    }
}

(:test)
module Fixture {
    const DAY = "2026-12-02";
    const EPOCH = 1796256000;

    function plan(raw) {
        return RunPlan.parse(raw, DAY);
    }

    function session(raw) {
        var services = new FakeServices();
        var session = new Session(services);
        session.setPlan(raw == null ? null : plan(raw));
        return session;
    }

    function speedFor(pace) {
        return 1000.0 / pace;
    }

    function close(a, b, eps) {
        var d = a - b;
        return d < eps && d > -eps;
    }

    function startedRunner(raw) {
        var session = session(raw);
        var runner = new FakeRunner(session, session.services);
        runner.tick(0.0, null);
        session.onWorkoutStarted();
        return runner;
    }
}
