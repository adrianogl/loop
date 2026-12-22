import Foundation
import LoopCore

enum WorkoutCalendarText {
    private typealias C = WorkoutCalendarConstants

    static func headline(kilometers: Double, month: Day, today: Day) -> (String, String) {
        let name = WorkoutCalendarModel.monthName(month)
        let primary = month.year == today.year ? String(format: C.monthFormat, name) : String(format: C.monthYearFormat, name, month.year)
        let secondary = kilometers > 0 ? String(format: C.monthKilometersFormat, TodayText.decimal(kilometers, fractionDigits: 0)) : C.monthWithoutRuns
        return (primary, secondary)
    }

    static func total(_ kilometers: Double) -> String? {
        kilometers > 0 ? TodayText.decimal(kilometers, fractionDigits: 1) : nil
    }

    static func title(_ period: ClosedRange<Day>) -> String {
        guard period.lowerBound != period.upperBound else { return WorkoutCalendarModel.dayTitle(period.lowerBound) }
        return String(format: C.periodFormat, period.lowerBound.day, WorkoutCalendarModel.dayMonth(period.upperBound))
    }

    static func stats(_ summary: WorkoutPeriodSummary) -> [WorkoutPeriodStat] {
        [
            WorkoutPeriodStat(value: TodayText.decimal(summary.kilometers, fractionDigits: 1), label: C.kilometerUnit),
            WorkoutPeriodStat(value: "\(summary.runs)", label: summary.runs == 1 ? C.runLabel : C.runsLabel),
            WorkoutPeriodStat(value: RunTimeText.total(summary.seconds), label: C.timeLabel),
            WorkoutPeriodStat(value: summary.paceSeconds.map(WorkoutListModel.clockText) ?? C.noPace, label: C.paceLabel),
        ]
    }

    static func accessibility(_ day: Day, info: WorkoutCalendarDay) -> String {
        var parts = [WorkoutCalendarModel.dayTitle(day)]
        if info.ran { parts.append([C.runLabel, total(info.kilometers).map { $0 + C.kilometerSuffix }].compactMap { $0 }.joined(separator: " ")) }
        if info.plannedRun { parts.append(C.plannedRunLabel) }
        if info.strength { parts.append(C.strengthLabel) }
        if info.plannedStrength { parts.append(C.plannedStrengthLabel) }
        return parts.joined(separator: C.separator)
    }
}
