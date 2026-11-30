import Foundation
import Insights
import TrainingCore

enum WeeklyEmailBuilder {
    private typealias C = WeeklyPublishConstants
    private typealias T = WeeklyPublishText

    static func payload(_ input: WeeklyPublishInput, timeZone: TimeZone = .current) -> WeeklyEmailPayload {
        WeeklyEmailPayload(
            version: C.emailVersion,
            weekStart: input.closedStart.iso,
            publishedAt: timestamp(input.publishedAt, timeZone: timeZone),
            trigger: input.trigger,
            closed: closed(input.report, index: input.closedIndex, strength: input.strengthDone),
            analysis: String(input.report.notification.prefix(C.analysisLimit)),
            next: next(input),
            watch: input.watch.map { WeeklyEmailWatch(count: $0.count, from: $0.from.iso, to: $0.to.iso) },
            appUrl: C.appUrl
        )
    }

    static func closed(_ report: WeeklyReport, index: Int?, strength: Int) -> WeeklyEmailClosed {
        WeeklyEmailClosed(
            label: T.weekLabel(index: index, first: report.start, last: report.start.adding(days: C.sundayOffset)),
            doneKm: decimal(report.doneKm),
            plannedKm: report.plannedKm.map(decimal),
            percent: report.percent,
            runs: report.runs,
            plannedRuns: report.runCount?.planned,
            quality: report.quality.map { WeeklyEmailCount(done: $0.done, planned: $0.planned) },
            long: report.long.map { WeeklyEmailLong(doneKm: decimal($0.doneKm), plannedKm: decimal($0.plannedKm)) },
            bestScore: report.best?.score,
            strength: strength
        )
    }

    static func next(_ input: WeeklyPublishInput) -> WeeklyEmailNext {
        let start = input.nextStart
        let sunday = start.adding(days: C.sundayOffset)
        let hasSunday = input.runs[sunday] != nil || !(input.strength[sunday] ?? []).isEmpty
        let last = hasSunday ? sunday : start.adding(days: C.saturdayOffset)
        let days = (0...start.days(until: last)).map { start.adding(days: $0) }.map { day in
            WeeklyEmailDay(
                day: day.iso, weekday: T.weekday(day), run: input.runs[day].map { String($0.prefix(C.runLimit)) },
                strength: (input.strength[day] ?? []).prefix(C.tagsPerDay).map { String($0.prefix(C.tagLimit)) }
            )
        }
        return WeeklyEmailNext(
            label: T.weekLabel(index: input.nextWeek?.index, first: start, last: last),
            totalKm: input.nextWeek.map { decimal($0.totalKm) },
            phase: input.nextWeek?.phase,
            reason: input.reason.map { String($0.prefix(C.reasonLimit)) },
            days: days
        )
    }

    static func runs(_ workouts: [TrainerWorkout], from start: Day) -> [Day: String] {
        let end = start.adding(days: C.sundayOffset)
        var result: [Day: String] = [:]
        for workout in workouts where workout.day >= start && workout.day <= end {
            if let line = T.runLine(workout) { result[workout.day] = line }
        }
        return result
    }

    static func weekInfo(_ week: TrainerWeek?) -> TrainerWeekInfo? {
        week.map { TrainerWeekInfo(index: $0.index, totalKm: $0.plannedMeters / C.metersPerKilometer, phase: T.phaseName($0.phase)) }
    }

    static func reason(_ version: TrainerVersion?) -> String? {
        guard let version, version.changes.contains(where: { $0.kind != .unchanged }) else { return nil }
        let summary = version.summary.trimmingCharacters(in: .whitespaces)
        return summary.isEmpty ? nil : summary
    }

    static func decimal(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    static func timestamp(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = timeZone
        return formatter.string(from: date)
    }

    static func encode(_ payload: WeeklyEmailPayload) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try? encoder.encode(payload)
    }

    static func outcome(status: Int?, body: Data? = nil) -> WeeklyEmailOutcome {
        guard let status else { return .retry }
        if status == C.unauthorizedStatus { return .unauthorized }
        if status == 200 {
            let response = body.flatMap { try? JSONDecoder().decode(WeeklyEmailResponse.self, from: $0) }
            switch response?.reason {
            case C.unverifiedReason: return .unverified
            case C.disabledReason: return .disabled
            default: return .done
            }
        }
        return C.droppedStatuses.contains(status) ? .drop : .retry
    }
}
