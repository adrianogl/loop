import Foundation
import LoopCore

extension TrainerEngineText {
    static func postponedLongSummary(_ postpone: TrainerLongPostpone) -> String {
        "Longão de \(dayLabel(postpone.from)) adiado para \(dayLabel(postpone.to)), só nesta semana."
    }

    static func restoredLongSummary(_ postpone: TrainerLongPostpone) -> String {
        "Longão voltou para \(dayLabel(postpone.from))."
    }

    static func postponedLongBeforeQuality(long: TrainerWorkout, quality: TrainerWorkout) -> TrainerSwapWarning {
        let name = quality.name
        let longDay = weekdayName(long.day)
        let text = "Com o longão de \(kilometers(long.totalMeters)) \(weekdayPreposition(long.day)) \(longDay), "
            + "\(name.withArticle) \(weekdayPreposition(quality.day)) \(weekdayName(quality.day)) \(comes(name)) no dia seguinte, sem recuperar. "
            + "Se der, troque \(weekdayName(quality.day)) com outro dia da semana."
        return TrainerSwapWarning(title: "\(name.short) logo depois do longão", text: text)
    }
}
