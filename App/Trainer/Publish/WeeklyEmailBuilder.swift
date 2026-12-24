import Foundation
import Insights
import LoopCore

enum WeeklyEmailBuilder {
    private typealias C = WeeklyPublishConstants
    private typealias T = WeeklyPublishText

    static func payload(_ input: WeeklyPublishInput, timeZone: TimeZone = .current) -> WeeklyEmailPayload {
        WeeklyEmailPayload(
            version: C.emailVersion,
            weekStart: input.closedStart.iso,
            publishedAt: timestamp(input.publishedAt, timeZone: timeZone),
            trigger: input.trigger,
            closed: closed(input),
            analysis: analysis(input.analysis),
            next: next(input),
            watch: input.watch.map {
                WeeklyEmailWatch(count: $0.count, runs: $0.runs, strength: $0.strength, from: $0.from.iso, to: $0.to.iso)
            }
        )
    }

    static func closed(_ input: WeeklyPublishInput) -> WeeklyEmailClosed {
        let report = input.report
        let count = WeeklyEmailClosedBuilder.strengthCount(input.strengthDays)
        return WeeklyEmailClosed(
            label: clip(T.weekLabel(index: input.closedIndex, total: input.planWeeks, first: report.start, last: report.start.adding(days: C.lastDayOffset)), C.labelLimit),
            doneKm: decimal(report.doneKm),
            plannedKm: report.plannedKm.map(decimal),
            percent: report.percent,
            runs: report.runs,
            plannedRuns: report.runCount?.planned,
            quality: report.quality.map { WeeklyEmailCount(done: $0.done, planned: $0.planned) },
            long: report.long.map { WeeklyEmailLong(doneKm: decimal($0.doneKm), plannedKm: decimal($0.plannedKm)) },
            bestScore: report.best?.score,
            strength: count?.done ?? 0,
            days: Array(input.closedDays.prefix(C.closedDaysLimit)),
            strengthDays: Array(input.strengthDays.prefix(C.strengthDaysLimit)),
            strengthSummary: count.map { clip(WeeklyEmailText.strengthSummary(done: $0.done, planned: $0.planned), C.summaryLimit) },
            weekScore: input.weekScore
        )
    }

    static func weekScore(_ display: WeekScoreDisplay?) -> WeeklyEmailWeekScore? {
        guard let display else { return nil }
        let score = display.score
        return WeeklyEmailWeekScore(
            score: score.value,
            headline: clip(display.headline, C.headlineLimit),
            aboveExpected: display.isAboveExpected,
            execution: score.execution,
            volume: score.volumePercent.map { min($0, C.percentLimit) },
            strength: score.strengthPlanned > 0 ? WeeklyEmailCount(done: score.strengthDone, planned: score.strengthPlanned) : nil,
            sleepMinutes: score.sleepSeconds.map { Int(($0 / C.secondsPerMinute).rounded()) },
            history: display.bars.map(\.value)
        )
    }

    static func analysis(_ sections: [WeeklyReviewSection]) -> [WeeklyEmailSection] {
        sections.prefix(C.sectionsLimit).map {
            WeeklyEmailSection(title: clip($0.title, C.sectionTitleLimit), text: clip($0.text, C.sectionTextLimit, keepsLines: true))
        }
    }

    static func next(_ input: WeeklyPublishInput) -> WeeklyEmailNext {
        let start = input.nextStart
        let busy = (input.runs.map(\.day) + input.strength.map(\.day)).compactMap(Day.init(iso:))
        let last = TrainerSendWindow.shownLast(weekStart: start, days: busy)
        return WeeklyEmailNext(
            label: clip(T.weekLabel(index: input.nextWeek?.index, total: input.planWeeks, first: start, last: last), C.labelLimit),
            totalKm: input.nextWeek.map { decimal($0.totalKm) },
            phase: input.nextWeek?.phase.map { clip($0, C.phaseLimit) },
            reason: input.reason.map { clip($0, C.reasonLimit) },
            runs: Array(input.runs.prefix(C.runsLimit)),
            restDays: input.restDays.map { clip($0, C.restDaysLimit) },
            strength: Array(input.strength.prefix(C.sessionsLimit))
        )
    }

    static func weekInfo(_ week: TrainerWeek?) -> TrainerWeekInfo? {
        week.map { TrainerWeekInfo(index: $0.number, totalKm: $0.plannedMeters / C.metersPerKilometer, phase: TrainerText.phaseName(of: $0) ?? T.phaseName($0.phase)) }
    }

    static func reason(_ version: TrainerVersion?) -> String? {
        guard let version, version.changes.contains(where: { $0.kind != .unchanged }) else { return nil }
        let summary = version.summary.trimmingCharacters(in: .whitespaces)
        return summary.isEmpty ? nil : summary
    }

    static func clip(_ text: String, _ limit: Int, keepsLines: Bool = false) -> String {
        let flat = keepsLines ? text : text.components(separatedBy: .newlines).joined(separator: " ")
        let trimmed = flat.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.unicodeScalars.count > limit else { return trimmed }
        var result = ""
        for character in trimmed {
            let candidate = result + String(character)
            guard candidate.unicodeScalars.count + C.ellipsis.unicodeScalars.count <= limit else { break }
            result = candidate
        }
        return result.trimmingCharacters(in: .whitespaces) + C.ellipsis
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
