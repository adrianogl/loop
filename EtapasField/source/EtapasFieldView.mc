import Toybox.Activity;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class EtapasFieldView extends WatchUi.DataField {
    var services;
    var session;
    var loader;
    var frozen = false;

    function initialize() {
        DataField.initialize();
        services = new Services();
        var demo = demoSession();
        frozen = demo != null;
        if (frozen) {
            session = demo;
        } else {
            session = new Session(services);
            session.setPlan(planOrSample(storedRun()));
        }
        loader = new RunLoader(method(:onRun));
    }

    function storedRun() {
        try {
            return Application.Storage.getValue(StorageKeys.RUN);
        } catch (e) {
            return null;
        }
    }

    function planOrSample(raw) {
        var plan = RunPlan.parse(raw, services.today());
        return plan != null ? plan : samplePlan();
    }

    (:debug)
    function samplePlan() {
        return RunPlan.parse(SampleRun.longRun(services.today()), services.today());
    }

    (:release)
    function samplePlan() {
        return null;
    }

    (:debug)
    function demoSession() {
        return Demo.session(DemoScene.SHOWN, services.today());
    }

    (:release)
    function demoSession() {
        return null;
    }

    function onRun(raw) {
        var plan = RunPlan.parse(raw, services.today());
        try {
            if (plan != null) {
                Application.Storage.setValue(StorageKeys.RUN, raw);
            } else {
                Application.Storage.deleteValue(StorageKeys.RUN);
            }
        } catch (e) {
        }
        if (frozen || (session.workoutStarted && session.plan != null)) {
            return;
        }
        session.setPlan(plan != null ? plan : samplePlan());
        WatchUi.requestUpdate();
    }

    function compute(info as Activity.Info) as Void {
        loader.tick(System.getTimer());
        if (frozen) {
            return;
        }
        var timerOn = info.timerState == Activity.TIMER_STATE_ON;
        var accuracy = info.currentLocationAccuracy;
        session.update(info.timerTime, info.elapsedDistance, info.currentHeartRate, timerOn, accuracy != null && accuracy >= Gps.USABLE);
    }

    function onWorkoutStarted() as Void {
        if (!frozen) {
            session.onWorkoutStarted();
        }
    }

    function onWorkoutStepComplete() as Void {
        if (!frozen) {
            session.onStepComplete();
        }
    }

    function onTimerReset() as Void {
        if (!frozen) {
            session.reset();
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Screens.draw(dc, session, getObscurityFlags());
    }
}
