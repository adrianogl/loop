import Toybox.Lang;

module Pace {
    function fromSpeed(metersPerSecond) {
        if (metersPerSecond == null || metersPerSecond <= 0) {
            return null;
        }
        return 1000.0 / metersPerSecond;
    }

    function toSpeed(secondsPerKm) {
        if (secondsPerKm == null || secondsPerKm <= 0) {
            return null;
        }
        return 1000.0 / secondsPerKm;
    }

    function fromSpeeds(low, high) {
        if (low == null || high == null || low <= 0 || high <= 0) {
            return null;
        }
        var slower = low < high ? low : high;
        var faster = low < high ? high : low;
        return [fromSpeed(slower), fromSpeed(faster)];
    }

    function average(seconds, meters) {
        if (meters == null || meters <= 0) {
            return null;
        }
        return seconds * 1000.0 / meters;
    }

    function state(pace, band, tolerance) {
        if (pace == null || band == null) {
            return BandState.WAIT;
        }
        if (pace < band[1] - tolerance) {
            return BandState.FAST;
        }
        if (pace > band[0] + tolerance) {
            return BandState.SLOW;
        }
        return BandState.OK;
    }

    function middle(band) {
        return band == null ? null : (band[0] + band[1]) / 2.0;
    }
}

class PaceWindow {
    var times;
    var meters;
    var head = 0;
    var count = 0;

    function initialize() {
        times = new [PaceRules.BUFFER];
        meters = new [PaceRules.BUFFER];
    }

    function reset() {
        head = 0;
        count = 0;
    }

    function add(timeMs, distance) {
        times[head] = timeMs;
        meters[head] = distance;
        head = (head + 1) % PaceRules.BUFFER;
        if (count < PaceRules.BUFFER) {
            count += 1;
        }
    }

    function pace() {
        if (count < 2) {
            return null;
        }
        var last = (head - 1 + PaceRules.BUFFER) % PaceRules.BUFFER;
        var oldest = last;
        for (var i = 1; i < count; i++) {
            var index = (last - i + PaceRules.BUFFER) % PaceRules.BUFFER;
            if (times[last] - times[index] > PaceRules.WINDOW_MS) {
                break;
            }
            oldest = index;
        }
        var meters30 = meters[last] - meters[oldest];
        if (oldest == last || meters30 < PaceRules.MIN_WINDOW_METERS) {
            return null;
        }
        return Pace.average((times[last] - times[oldest]) / 1000.0, meters30);
    }
}
