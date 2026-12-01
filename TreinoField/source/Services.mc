import Toybox.Activity;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;

class Services {
    function initialize() {
    }

    function epoch() {
        return Time.now().value();
    }

    function today() {
        var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        return info.year.format("%04d") + "-" + info.month.format("%02d") + "-" + info.day.format("%02d");
    }

    function nativeStep() {
        if (!(Activity has :getCurrentWorkoutStep)) {
            return null;
        }
        var info = null;
        try {
            info = Activity.getCurrentWorkoutStep();
        } catch (e) {
            return null;
        }
        if (info == null) {
            return null;
        }
        var step = info.step;
        var rep = 0;
        if (step instanceof Activity.WorkoutIntervalStep) {
            rep = step.repetitionNumber == null ? 0 : step.repetitionNumber;
            var resting = info.intensity == Intensity.REST || info.intensity == Intensity.RECOVERY;
            step = resting && step.restStep != null ? step.restStep : step.activeStep;
        }
        if (!(step instanceof Activity.WorkoutStep)) {
            return [info.intensity, null, null, 0, 0, rep];
        }
        var speed = step.targetType == NativeStep.TARGET_SPEED;
        return [info.intensity, step.durationType, step.durationValue, speed ? step.targetValueLow : 0, speed ? step.targetValueHigh : 0, rep];
    }
}
