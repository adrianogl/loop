import Foundation
import LoopCore

enum WorkoutCalendarModel {
    private typealias C = WorkoutCalendarConstants

    static func monthStart(_ day: Day) -> Day {
        Day(year: day.year, month: day.month, day: 1)
    }

    static func shift(_ month: Day, by months: Int) -> Day {
        let index = month.year * 12 + (month.month - 1) + months
        return Day(year: index / 12, month: index % 12 + 1, day: 1)
    }

    static func grid(month: Day) -> [Day] {
        let first = monthStart(month)
        let next = shift(first, by: 1)
        let start = first.weekStart
        let lastDay = next.adding(days: -1)
        let end = lastDay.weekStart.adding(days: 6)
        return (0...start.days(until: end)).map { start.adding(days: $0) }
    }

    static func monthEnd(_ month: Day) -> Day {
        shift(monthStart(month), by: 1).adding(days: -1)
    }

    static func plannedRange(month: Day, today: Day) -> ClosedRange<Day>? {
        let first = max(monthStart(month), today)
        let last = monthEnd(month)
        return first <= last ? first...last : nil
    }

    static func defaultSelection(month: Day, today: Day) -> Day {
        monthStart(today) == monthStart(month) ? today : monthStart(month)
    }

    static func days(rows: [WorkoutRowData], planned: [WorkoutPlannedItem] = []) -> [String: WorkoutCalendarDay] {
        planned.reduce(into: doneDays(rows)) { result, item in
            var day = result[item.day] ?? WorkoutCalendarDay()
            day.plannedRun = day.plannedRun || (item.hasRun && !day.ran)
            day.plannedStrength = day.plannedStrength || (item.hasStrength && !day.strength)
            result[item.day] = day
        }
    }

    private static func doneDays(_ rows: [WorkoutRowData]) -> [String: WorkoutCalendarDay] {
        rows.reduce(into: [:]) { result, row in
            if row.isStrength {
                result[row.dayIso, default: WorkoutCalendarDay()].strength = true
            } else {
                result[row.dayIso, default: WorkoutCalendarDay()].ran = true
                result[row.dayIso, default: WorkoutCalendarDay()].kilometers += row.kilometers ?? 0
            }
        }
    }

    static func weeks(month: Day) -> [[Day]] {
        let days = grid(month: month)
        return stride(from: 0, to: days.count, by: C.daysPerWeek).map { Array(days[$0..<($0 + C.daysPerWeek)]) }
    }

    static func contains(_ day: Day, month: Day) -> Bool {
        day.month == month.month && day.year == month.year
    }

    static func period(week: [Day], month: Day) -> ClosedRange<Day>? {
        let days = week.filter { contains($0, month: month) }
        guard let first = days.first, let last = days.last else { return nil }
        return first...last
    }

    static func kilometers(_ days: [Day], month: Day, info: [String: WorkoutCalendarDay]) -> Double {
        days.filter { contains($0, month: month) }.compactMap { info[$0.iso]?.kilometers }.reduce(0, +)
    }

    static func period(from anchor: Day, to day: Day) -> ClosedRange<Day> {
        min(anchor, day)...max(anchor, day)
    }

    static func day(at point: CGPoint, width: CGFloat, cellHeight: CGFloat, month: Day) -> Day? {
        let weeks = weeks(month: month)
        let columnWidth = (width - C.totalWidth) / CGFloat(C.daysPerWeek)
        guard columnWidth > 0, !weeks.isEmpty else { return nil }
        let row = min(max(Int((point.y / (cellHeight + C.rowSpacing)).rounded(.down)), 0), weeks.count - 1)
        let column = min(max(Int((point.x / columnWidth).rounded(.down)), 0), C.daysPerWeek - 1)
        let day = weeks[row][column]
        return contains(day, month: month) ? day : nil
    }

    static func rows(_ rows: [WorkoutRowData], in period: ClosedRange<Day>) -> [WorkoutRowData] {
        let isos = period.lowerBound.iso...period.upperBound.iso
        return rows.filter { isos.contains($0.dayIso) }
    }

    static func summary(_ rows: [WorkoutRowData]) -> WorkoutPeriodSummary {
        let runs = rows.filter { !$0.isStrength }
        let paced = runs.compactMap { run -> (kilometers: Double, seconds: Double)? in
            guard let kilometers = run.kilometers, kilometers > 0, let seconds = run.movingSeconds, seconds > 0 else { return nil }
            return (kilometers, seconds)
        }
        let pacedKilometers = paced.map(\.kilometers).reduce(0, +)
        return WorkoutPeriodSummary(
            runs: runs.count,
            strength: rows.count - runs.count,
            kilometers: runs.compactMap(\.kilometers).reduce(0, +),
            seconds: runs.compactMap(\.movingSeconds).reduce(0, +),
            paceSeconds: pacedKilometers > 0 ? paced.map(\.seconds).reduce(0, +) / pacedKilometers : nil
        )
    }

    static func monthName(_ month: Day) -> String {
        format(month, C.monthNameFormat).capitalizedFirst
    }

    static func dayTitle(_ day: Day) -> String {
        format(day, C.dayTitleFormat).capitalizedFirst
    }

    static func dayMonth(_ day: Day) -> String {
        format(day, C.dayMonthFormat)
    }

    private static func format(_ day: Day, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = WorkoutConstants.locale
        formatter.dateFormat = pattern
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .now
        return formatter.string(from: date)
    }
}

private extension String {
    var capitalizedFirst: String {
        prefix(1).uppercased() + dropFirst()
    }
}
