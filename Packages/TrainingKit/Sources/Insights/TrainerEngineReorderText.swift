import Foundation
import TrainingCore

extension TrainerEngineText {
    static let reorderedWeekSummary = "Semana reorganizada por você."
    static let reorderedOffRationale = "Dia livre na semana reorganizada."

    static func reorderEveOfLong(quality: TrainerWorkout, long: TrainerWorkout, fix: TrainerReorderFix?) -> TrainerReorderWarning {
        let name = reorderName(quality)
        var text = "O longão de \(kilometers(long.totalMeters)) vem logo depois, sem recuperar."
        if let fix { text += " Dá para passar o longão para \(weekdayName(fix.target)), que fica livre." }
        return TrainerReorderWarning(
            kind: .eveOfLong, first: quality.day, second: long.day, title: "\(name) na véspera do longão", text: text, fix: fix
        )
    }

    static func reorderAfterLong(long: TrainerWorkout, quality: TrainerWorkout) -> TrainerReorderWarning {
        let name = reorderName(quality)
        return TrainerReorderWarning(
            kind: .afterLong, first: long.day, second: quality.day, title: "\(name) logo depois do longão",
            text: "Vem no dia seguinte ao longão de \(kilometers(long.totalMeters)), sem recuperar.", fix: nil
        )
    }

    static func reorderBackToBack(_ first: TrainerWorkout, _ second: TrainerWorkout) -> TrainerReorderWarning {
        TrainerReorderWarning(
            kind: .backToBack, first: first.day, second: second.day, title: "Dois treinos fortes seguidos",
            text: "\(reorderName(first)) \(weekdayPreposition(first.day)) \(weekdayName(first.day)) e "
                + "\(reorderName(second).lowercasedUnlessVO2) \(weekdayPreposition(second.day)) \(weekdayName(second.day)), sem dia leve no meio.",
            fix: nil
        )
    }

    static func reorderLongFix(_ day: Day) -> String {
        "Longão \(weekdayPreposition(day)) \(weekdayName(day))"
    }

    private static func reorderName(_ workout: TrainerWorkout) -> String {
        titleName(kind: workout.kind, method: workout.method, variant: workout.variant)
    }
}

private extension String {
    var lowercasedUnlessVO2: String {
        self == TrainerEngineText.dayKindName(.vo2max) ? self : lowercased()
    }
}
