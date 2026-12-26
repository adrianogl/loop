import Foundation
import LoopCore

extension TrainerEngineText {
    static let longMissStrong = "trecho forte fora do alvo"
    static let longKeptEasy = "O próximo treino forte vem antes de dois dias leves, então este longão fica todo leve."

    static func longFinishName(_ finish: TrainerLongFinish) -> String {
        switch finish {
        case .progressive: "fim progressivo"
        case .fastFinish: "final forte"
        case .marathonBlocks: "blocos em ritmo de maratona"
        }
    }

    static func longFinishAdvanced(_ day: Day, to next: TrainerLongFinish) -> String {
        "O longão de \(date(day)) fechou com o trecho forte no alvo, sem queda de pace e com FC estável. O próximo com trecho forte terá \(longFinishName(next))."
    }

    static func longFinishMissed(_ day: Day, reasons: [String], back: TrainerLongFinish?) -> String {
        let text = "O longão de \(date(day)) não fechou: \(reasons.joined(separator: ", "))."
        return back.map { "\(text) O próximo com trecho forte volta para \(longFinishName($0))." } ?? text
    }

    static let strongLongRestTitle = "Pouco descanso depois do longão forte"

    static func strongLongRest(long: TrainerWorkout, quality: TrainerWorkout) -> String {
        let name = titleName(kind: quality.kind, method: quality.method, variant: quality.variant)
        let lowered = name == dayKindName(.vo2max) ? name : name.lowercased()
        let gap = long.day.days(until: quality.day) > 1 ? "vem com só um dia leve no meio" : "vem logo no dia seguinte"
        return "O longão \(weekdayPreposition(long.day)) \(weekdayName(long.day)) tem trecho forte, e \(qualityArticle(quality.variant)) \(lowered) "
            + "\(weekdayPreposition(quality.day)) \(weekdayName(quality.day)) \(gap). Prefira dois dias leves."
    }
}
