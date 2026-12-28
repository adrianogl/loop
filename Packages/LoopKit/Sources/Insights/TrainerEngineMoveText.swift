import Foundation
import LoopCore

extension TrainerEngineText {
    static func movedWorkoutSummary(_ move: TrainerWorkoutMove, title: String) -> String {
        let postponed = TrainerWorkoutName(title: title)?.agreeing("adiado", "adiada", "adiados", "adiadas") ?? "adiado"
        return "\(title) de \(dayLabel(move.from)) \(postponed) para \(dayLabel(move.to))."
    }

    static func undoneMoveSummary(_ move: TrainerWorkoutMove, title: String) -> String {
        "\(title) \(TrainerWorkoutName(title: title)?.isPlural == true ? "voltaram" : "voltou") para \(dayLabel(move.from))."
    }

    static func comes(_ name: TrainerWorkoutName) -> String { name.isPlural ? "vêm" : "vem" }

    static func movedQualityAfterLong(moved: TrainerWorkout, long: TrainerWorkout) -> TrainerSwapWarning {
        let name = moved.name
        let text = "\(name.sentenceStart) \(weekdayPreposition(moved.day)) \(weekdayName(moved.day)) \(comes(name)) no dia seguinte "
            + "ao longão de \(kilometers(long.totalMeters)), sem recuperar."
        return TrainerSwapWarning(title: "\(name.short) logo depois do longão", text: text)
    }
}
