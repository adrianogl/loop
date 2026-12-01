import Toybox.Lang;
import Toybox.Math;

module Format {
    function round(value) {
        return Math.round(value.toFloat()).toNumber();
    }

    function clock(totalSeconds) {
        var seconds = totalSeconds < 0 ? -totalSeconds : totalSeconds;
        if (seconds >= 3600) {
            return (seconds / 3600).format("%d") + ":" + ((seconds % 3600) / 60).format("%02d") + ":" + (seconds % 60).format("%02d");
        }
        return (seconds / 60).format("%d") + ":" + (seconds % 60).format("%02d");
    }

    function pace(secondsPerKm) {
        if (secondsPerKm == null) {
            return Words.NO_PACE;
        }
        var seconds = round(secondsPerKm);
        if (seconds <= 0 || seconds >= PaceRules.MAX_SHOWN) {
            return Words.NO_PACE;
        }
        return clock(seconds);
    }

    function tenths(meters) {
        var value = round(meters / 100.0);
        if (value < 0) {
            value = 0;
        }
        return (value / 10).format("%d") + Words.COMMA + (value % 10).format("%d");
    }

    function km(meters) {
        var whole = round(meters);
        if (whole % 1000 == 0) {
            return (whole / 1000).format("%d");
        }
        return tenths(meters);
    }

    function distance(meters) {
        if (meters >= 1000) {
            return km(meters) + Words.KM;
        }
        var value = round(meters / 10.0) * 10;
        if (value < 0) {
            value = 0;
        }
        return value.format("%d") + Words.M;
    }

    function signedSeconds(seconds) {
        var value = round(seconds);
        if (value > 0) {
            return Words.PLUS + value.format("%d") + Words.S;
        }
        if (value < 0) {
            return Words.MINUS + (-value).format("%d") + Words.S;
        }
        return "0" + Words.S;
    }

    function band(slow, fast) {
        return pace(slow) + Words.DASH + pace(fast);
    }
}
