import Foundation
import Insights
import LoopCore
import WorkoutAnalysis

extension Day {
    var chartDate: Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }
}

enum TodayText {
    typealias C = TodayConstants

    static func goalClock(_ seconds: Double) -> String {
        let text = WorkoutFormat.clock(seconds)
        return text.hasSuffix(":00") && text.split(separator: ":").count == 3 ? String(text.dropLast(3)) : text
    }

    static func decimal(_ value: Double, fractionDigits: Int) -> String {
        value.formatted(.number.precision(.fractionLength(fractionDigits)).locale(WorkoutConstants.locale))
    }

    static func signed(_ value: Double, fractionDigits: Int = 0) -> String {
        let magnitude = decimal(abs(value), fractionDigits: fractionDigits)
        if value > 0 { return "+" + magnitude }
        if value < 0, Double(magnitude.replacingOccurrences(of: ",", with: ".")) != 0 { return C.minusSign + magnitude }
        return magnitude
    }

    static func subtitle(date: String, sync: SyncStatus, isStale: Bool, now: Date = .now) -> String {
        guard let status = syncText(sync, isStale: isStale, now: now) else { return date }
        return date + C.syncSeparator + status
    }

    static func syncText(_ sync: SyncStatus, isStale: Bool, now: Date) -> String? {
        switch sync {
        case .running(let progress):
            let percent = Int((min(max(progress, 0), 1) * 100).rounded())
            return percent > 0 ? String(format: C.syncingFormat, percent) : C.syncing
        case .failed:
            return C.syncFailed
        case _ where isStale:
            return C.syncRefreshing
        case .finished(let date):
            guard now.timeIntervalSince(date) >= C.syncUpdatedNowSeconds else { return C.syncUpdatedNow }
            return String(format: C.syncUpdatedAtFormat, date.formatted(.dateTime.hour().minute().locale(WorkoutConstants.locale)))
        case .idle:
            return nil
        }
    }

    static func tomorrow(_ title: String, detail: String?) -> String {
        let lowered = title.prefix(1).lowercased() + title.dropFirst()
        return String(format: C.workoutTomorrowFormat, [lowered, detail].compactMap { $0 }.joined(separator: C.planDetailSeparator))
    }

    static func volumeLink(_ series: VolumeSeries) -> String? {
        guard series.points.count > 1 else { return nil }
        typealias W = WeeklyReportConstants
        let average = series.closedAverage.map { String(format: W.historyAverageFormat, decimal($0, fractionDigits: 0)) } ?? ""
        return String(format: W.historyLinkFormat, series.points.count) + average
    }

    static func monthPart(_ day: Day) -> String {
        if day.day <= C.earlyMonthLimit { return "início" }
        if day.day <= C.midMonthLimit { return "meados" }
        return "fim"
    }

    static func goalSentence(crossing: GoalCrossing, goalSeconds: Double?, hasPrediction: Bool, raceDay: Day?) -> String? {
        guard let goalSeconds, hasPrediction else { return nil }
        switch crossing {
        case .noGoal:
            return nil
        case .alreadyBeaten:
            return C.goalBeaten
        case .unreachable:
            return C.goalUnreachable
        case .on(let day):
            var suffix = ""
            if let raceDay, day > raceDay {
                let weeks = Int((Double(raceDay.days(until: day)) / C.daysPerWeek).rounded())
                if weeks >= 1 {
                    suffix = String(format: C.goalAfterRace, weeks, weeks == 1 ? "semana" : "semanas")
                }
            }
            return String(format: C.goalOn, goalClock(goalSeconds), monthPart(day), C.months[day.month - 1], suffix)
        }
    }

    static func countdown(days: Int?, priority: String?) -> String? {
        guard let days else { return nil }
        if days == 0 { return "prova \(priority ?? "") hoje".replacingOccurrences(of: "  ", with: " ") }
        let unit = days == 1 ? "dia" : "dias"
        return "prova \(priority ?? "") em \(days) \(unit)".replacingOccurrences(of: "  ", with: " ")
    }

    static func readinessDate(_ day: Day) -> String {
        day.chartDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(WorkoutConstants.locale))
    }

    static func sleepDuration(_ seconds: Int) -> String {
        "\(seconds / 3_600)h\(String(format: "%02d", (seconds % 3_600) / 60))"
    }
}
