import Toybox.Lang;

class Drift {
    var active = false;
    var expected = 0.0;
    var limit = DriftRules.EASY_LIMIT;
    var elapsed = 0.0;
    var baseBeats = 0.0;
    var baseMeters = 0.0;
    var baseSeconds = 0.0;
    var nowBeats = 0.0;
    var nowMeters = 0.0;
    var nowSeconds = 0.0;

    function begin(expectedSeconds, aLimit) {
        active = true;
        expected = expectedSeconds.toFloat();
        limit = aLimit;
        elapsed = 0.0;
        baseBeats = 0.0;
        baseMeters = 0.0;
        baseSeconds = 0.0;
        nowBeats = 0.0;
        nowMeters = 0.0;
        nowSeconds = 0.0;
    }

    function stop() {
        active = false;
    }

    function add(seconds, meters, heartRate, flat) {
        if (!active || seconds <= 0) {
            return;
        }
        var inBase = elapsed < expected / 3.0;
        elapsed += seconds;
        if (!flat || heartRate == null || heartRate <= 0 || meters / seconds < DriftRules.MIN_SPEED) {
            return;
        }
        if (inBase) {
            baseBeats += heartRate * seconds;
            baseMeters += meters;
            baseSeconds += seconds;
        } else {
            nowBeats += heartRate * seconds;
            nowMeters += meters;
            nowSeconds += seconds;
        }
    }

    function value() {
        if (baseSeconds < DriftRules.MIN_BASE_S || nowSeconds < DriftRules.MIN_CURRENT_S || baseMeters <= 0 || nowMeters <= 0) {
            return null;
        }
        var base = baseBeats / baseMeters;
        var now = nowBeats / nowMeters;
        return (now / base - 1.0) * 100.0;
    }

    function alert() {
        if (!active) {
            return false;
        }
        var drift = value();
        return drift != null && drift > limit;
    }
}
