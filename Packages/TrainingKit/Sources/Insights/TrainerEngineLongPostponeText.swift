import Foundation
import TrainingCore

extension TrainerEngineText {
    static func postponedLongSummary(_ postpone: TrainerLongPostpone) -> String {
        "Longão de \(dayLabel(postpone.from)) adiado para \(dayLabel(postpone.to)), só nesta semana."
    }

    static func restoredLongSummary(_ postpone: TrainerLongPostpone) -> String {
        "Longão voltou para \(dayLabel(postpone.from))."
    }

    static func postponedLongBeforeQuality(long: TrainerWorkout, quality: TrainerWorkout) -> TrainerSwapWarning {
        let name = titleName(kind: quality.kind, method: quality.method, variant: quality.variant)
        let lowered = name == dayKindName(.vo2max) ? name : name.lowercased()
        let article = quality.variant == .hills ? "as" : "o"
        let longDay = weekdayName(long.day)
        let text = "Com o longão de \(kilometers(long.totalMeters)) \(weekdayPreposition(long.day)) \(longDay), "
            + "\(article) \(lowered) \(weekdayPreposition(quality.day)) \(weekdayName(quality.day)) vem no dia seguinte, sem recuperar. "
            + "Se der, troque \(weekdayName(quality.day)) com outro dia da semana."
        return TrainerSwapWarning(title: "\(name) logo depois do longão", text: text)
    }
}
