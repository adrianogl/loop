import Foundation
import TrainingCore
import WorkoutAnalysis

enum RunTimeText {
    private typealias C = RunTimeConstants

    static func range(_ range: RunTimeRange) -> String {
        let low = Int((range.fastest / 60).rounded(.down))
        let high = max(Int((range.slowest / 60).rounded(.up)), low)
        let text: String
        if low == high {
            text = minutes(low)
        } else if high < 60 {
            text = "\(low)\(C.separator)\(high)\(C.minutesSuffix)"
        } else {
            text = "\(minutes(low))\(C.separator)\(minutes(high))"
        }
        return range.approximate ? C.approximatePrefix + text : text
    }

    static func step(_ range: RunTimeRange, repeated: Bool) -> String {
        let text = range.fastest.rounded() == range.slowest.rounded()
            ? WorkoutFormat.clock(range.fastest)
            : "\(WorkoutFormat.clock(range.fastest))\(C.separator)\(WorkoutFormat.clock(range.slowest))"
        return repeated ? text + C.eachSuffix : text
    }

    static func duration(_ range: RunTimeRange, repeated: Bool) -> String {
        let text: String
        if range.slowest < C.secondsPerMinute {
            let low = Int(range.fastest.rounded())
            let high = max(Int(range.slowest.rounded()), low)
            text = (low == high ? "\(low)" : "\(low)\(C.separator)\(high)") + C.secondsSuffix
        } else if range.slowest < C.clockLimitSeconds {
            return step(range, repeated: repeated)
        } else {
            text = Self.range(RunTimeRange(fastest: range.fastest, slowest: range.slowest))
        }
        return repeated ? text + C.eachSuffix : text
    }

    static func duration(meters: Double, paceLow: Double?, paceHigh: Double?, repeated: Bool) -> String? {
        estimate(meters: meters, paceLow: paceLow, paceHigh: paceHigh).map { duration($0, repeated: repeated) }
    }

    static func estimate(meters: Double, paceLow: Double?, paceHigh: Double?) -> RunTimeRange? {
        guard meters > 0, let paceLow, let paceHigh, paceLow > 0, paceHigh > 0 else { return nil }
        let km = meters / WorkoutConstants.metersPerKilometer
        return RunTimeRange(fastest: km * min(paceLow, paceHigh), slowest: km * max(paceLow, paceHigh))
    }

    private static func minutes(_ total: Int) -> String {
        total >= 60 ? String(format: C.hoursFormat, total / 60, total % 60) : "\(total)\(C.minutesSuffix)"
    }
}
