import Foundation
import Insights

enum ProfileYearText {
    private typealias C = ProfileYearConstants

    static func run(_ totals: YearTotals) -> [ProfileYearColumn] {
        let hours = Int((totals.runSeconds / C.secondsPerHour).rounded())
        return [
            ProfileYearColumn(value: number(Int(totals.runKm.rounded())), label: C.kilometers),
            ProfileYearColumn(value: number(totals.runs), label: totals.runs == 1 ? "corrida" : "corridas"),
            ProfileYearColumn(value: number(hours), label: hourLabel(hours)),
        ]
    }

    static func strength(_ totals: YearTotals, sets: ProfileYearSets) -> [ProfileYearColumn] {
        let hours = Int((totals.strengthSeconds / C.secondsPerHour).rounded())
        let workouts = totals.strengthDays.count
        return [
            setsColumn(sets),
            ProfileYearColumn(value: number(workouts), label: workouts == 1 ? "treino" : "treinos"),
            ProfileYearColumn(value: number(hours), label: hourLabel(hours)),
        ].compactMap { $0 }
    }

    static func spoken(_ title: String, _ columns: [ProfileYearColumn]) -> String {
        ([title] + columns.map { $0.value == C.pending ? $0.label : "\($0.value) \($0.label)" }).joined(separator: C.spokenSeparator)
    }

    private static func setsColumn(_ sets: ProfileYearSets) -> ProfileYearColumn? {
        switch sets {
        case .hidden: nil
        case .counting: ProfileYearColumn(value: C.pending, label: C.countingSets)
        case .total(let total): ProfileYearColumn(value: number(total), label: total == 1 ? "série" : "séries")
        }
    }

    private static func hourLabel(_ hours: Int) -> String { hours == 1 ? "hora" : "horas" }

    private static func number(_ value: Int) -> String {
        value.formatted(.number.locale(WorkoutConstants.locale))
    }
}
