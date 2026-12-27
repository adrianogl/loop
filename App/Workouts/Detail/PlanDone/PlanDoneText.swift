import Foundation

enum PlanDoneText {
    private typealias C = PlanDoneConstants

    static func explanation(_ table: PlanDoneTable) -> [DSExplanationItem] {
        ExplanationConstants.trainingEffect.filter { item in table.rows.contains { $0.title == item.title } }
    }

    static func spoken(_ row: PlanDoneRow) -> String {
        [
            speech(row.title), row.planned.map { "\(C.planned) \(speech($0))" } ?? C.missingSpoken, "\(C.done) \(speech(row.done))", row.word,
        ].compactMap { $0 }.joined(separator: C.spokenSeparator)
    }

    private static func speech(_ text: String) -> String {
        C.spokenReplacements.reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    static func distance(from range: ClosedRange<Int>, to value: Int, text: (Int) -> String) -> String {
        if range.contains(value) { return range.lowerBound == range.upperBound ? C.equal : C.inside }
        return value > range.upperBound
            ? String(format: C.aboveFormat, text(value - range.upperBound)) : String(format: C.belowFormat, text(range.lowerBound - value))
    }

    static func pace(_ delta: Int) -> String {
        delta == 0 ? C.equal : String(format: delta < 0 ? C.fasterFormat : C.slowerFormat, abs(delta))
    }

    static func gap(_ seconds: Int) -> String {
        String(format: seconds < 0 ? C.fasterGapFormat : C.gapFormat, abs(seconds))
    }

    static func range(_ range: ClosedRange<Int>) -> String {
        range.lowerBound == range.upperBound ? "\(range.lowerBound)" : "\(range.lowerBound)\(C.rangeSeparator)\(range.upperBound)"
    }

    static func duration(_ seconds: Int) -> String {
        Double(seconds) < C.secondsPerMinute
            ? String(format: C.secondsFormat, seconds) : String(format: C.minutesFormat, Int((Double(seconds) / C.secondsPerMinute).rounded()))
    }

    static func effect(_ tenths: Int) -> String {
        TodayText.decimal(Double(tenths) / C.effectScale, fractionDigits: 1)
    }
}
