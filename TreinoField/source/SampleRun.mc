import Toybox.Lang;

(:debug)
module SampleRun {
    function heat(epoch) {
        var hour = epoch - epoch % 3600;
        return [[hour, 0], [hour + 3600, 4], [hour + 7200, 9]];
    }

    function run(day, epoch, label, total, steps, ring) {
        return {
            RunKeys.VERSION => RunLimits.VERSION,
            RunKeys.DAY => day,
            RunKeys.LABEL => label,
            RunKeys.TOTAL => total,
            RunKeys.STEPS => steps,
            RunKeys.RING => ring,
            RunKeys.HEAT => heat(epoch)
        };
    }

    function longRun(day, epoch) {
        return run(day, epoch, "LONGÃO", 22000, [
            [0, 2000, 0, 377, 363, 0, 0, 0, 0, 1, 2],
            [1, 5000, 0, 352, 338, 1, 2, 0, 0, 1, 2],
            [1, 1000, 0, 369, 355, 1, 1, 0, 0, 1, 2],
            [1, 6000, 0, 352, 338, 1, 2, 0, 0, 1, 2],
            [1, 800, 0, 338, 324, 1, 3, 0, 0, 1, 2],
            [1, 5200, 0, 352, 338, 1, 2, 0, 0, 1, 2],
            [4, 2000, 0, 390, 370, 2, 0, 0, 0, 0, 2]
        ], [[0, 2000], [0, 18000], [0, 2000]]);
    }

    function intervals(day, epoch) {
        var steps = [[0, 2000, 0, 377, 363, -1, 0, 0, 0, 0, 1]];
        for (var i = 1; i <= 5; i++) {
            steps.add([2, 1000, 0, 238, 232, i - 1, 0, i, 5, 1, 5]);
            steps.add([3, 0, 90, 0, 0, -1, 0, 0, 0, 0, 1]);
        }
        steps.add([4, 2000, 0, 390, 370, -1, 0, 0, 0, 0, 1]);
        return run(day, epoch, "VO2", 9000, steps, [[1, 1000], [1, 1000], [1, 1000], [1, 1000], [1, 1000]]);
    }

    function blocks(day, epoch) {
        return run(day, epoch, "LIMIAR", 15200, [
            [0, 2000, 0, 377, 363, 0, 0, 0, 0, 1, 1],
            [1, 3000, 0, 262, 254, 1, 0, 0, 0, 1, 4],
            [3, 600, 0, 0, 0, 2, 0, 0, 0, 0, 1],
            [1, 3000, 0, 262, 254, 3, 0, 0, 0, 1, 4],
            [3, 600, 0, 0, 0, 4, 0, 0, 0, 0, 1],
            [1, 3000, 0, 262, 254, 5, 0, 0, 0, 1, 4],
            [4, 2000, 0, 390, 370, 6, 0, 0, 0, 0, 1]
        ], [[0, 2000], [0, 3000], [2, 600], [0, 3000], [2, 600], [0, 3000], [0, 2000]]);
    }
}
