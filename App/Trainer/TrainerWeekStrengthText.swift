import SwiftUI

enum TrainerWeekStrengthText {
    private typealias C = TrainerWeekStrengthSetsConstants
    private typealias B = TrainerWeekBoardConstants

    static func label(_ sets: TrainerWeekStrengthSets) -> String {
        ([total(sets)] + details(sets)).joined(separator: B.labelSeparator)
    }

    static func caption(_ sets: TrainerWeekStrengthSets) -> Text {
        let total = Text(total(sets)).fontWeight(.semibold).foregroundStyle(BrandColors.text)
        let details = Text(details(sets).map { B.captionSeparator + $0 }.joined()).foregroundStyle(BrandColors.dim)
        return Text("\(total)\(details)")
    }

    static func timeParts(_ time: String) -> (number: String, unit: String?) {
        let suffix = B.space + B.minuteUnit
        return time.hasSuffix(suffix) ? (String(time.dropLast(suffix.count)), B.minuteUnit) : (time, nil)
    }

    private static func total(_ sets: TrainerWeekStrengthSets) -> String { count(sets.total, C.setNames) }

    private static func details(_ sets: TrainerWeekStrengthSets) -> [String] {
        [
            sets.exercises.isEmpty ? nil : count(sets.exercises.count, C.exerciseNames),
            sets.supersets > 0 ? count(sets.supersets, C.supersetNames) : nil,
            sets.circuits > 0 ? count(sets.circuits, C.circuitNames) : nil,
        ].compactMap { $0 }
    }

    private static func count(_ value: Int, _ names: (one: String, many: String)) -> String {
        "\(value) \(value == 1 ? names.one : names.many)"
    }
}
