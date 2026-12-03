import Foundation
import TrainingCore

extension TrainerEngineText {
    static func movedWorkoutSummary(_ move: TrainerWorkoutMove, title: String) -> String {
        "\(title) de \(dayLabel(move.from)) adiado para \(dayLabel(move.to))."
    }

    static func undoneMoveSummary(_ move: TrainerWorkoutMove, title: String) -> String {
        "\(title) voltou para \(dayLabel(move.from))."
    }

    static func movedQualityAfterLong(moved: TrainerWorkout, long: TrainerWorkout) -> TrainerSwapWarning {
        let name = titleName(kind: moved.kind, method: moved.method, variant: moved.variant)
        let lowered = name == dayKindName(.vo2max) ? name : name.lowercased()
        let article = moved.variant == .hills ? "as" : "o"
        let text = "\(article.capitalized) \(lowered) \(weekdayPreposition(moved.day)) \(weekdayName(moved.day)) vem no dia seguinte "
            + "ao longão de \(kilometers(long.totalMeters)), sem recuperar."
        return TrainerSwapWarning(title: "\(name) logo depois do longão", text: text)
    }
}
