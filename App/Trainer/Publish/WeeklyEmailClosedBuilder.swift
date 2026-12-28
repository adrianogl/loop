import Foundation
import Insights
import LoopCore

enum WeeklyEmailClosedBuilder {
    private typealias C = WeeklyPublishConstants
    private typealias E = WeeklyEmailText

    static func status(_ day: WeeklyDay, publishedOn: Day) -> WeeklyReviewStatus {
        if day.day >= publishedOn, day.state == .pending || day.state == .missed { return .upcoming }
        return switch day.state {
        case .done: day.plannedKm == nil ? .extra : .done
        case .partial: .partial
        case .missed, .pending: .missed
        case .off: .off
        }
    }

    static func days(_ report: WeeklyReport, workouts: [TrainerWorkout], runs: [WeeklyClosedRun], publishedOn: Day) -> [WeeklyEmailClosedDay] {
        report.days.map { day in
            let dayRuns = runs.filter { $0.day == day.day }
            return WeeklyEmailClosedDay(
                day: day.day.iso,
                weekday: WeeklyEmailBuilder.clip(WeeklyPublishText.weekday(day.day), C.weekdayLimit),
                planned: planned(day, workout: workouts.first { $0.day == day.day && $0.kind != .off }),
                done: done(dayRuns),
                score: dayRuns.compactMap(\.score).max(),
                status: status(day, publishedOn: publishedOn)
            )
        }
    }

    static func planned(_ day: WeeklyDay, workout: TrainerWorkout?) -> WeeklyEmailEntry? {
        if let workout {
            return entry(workout.title, detail: plannedDetail(workout))
        }
        return day.plannedKm.map { entry(E.plannedFallback(day.label, km: $0), detail: nil) }
    }

    static func plannedDetail(_ workout: TrainerWorkout) -> String? {
        let works = workout.steps.filter { $0.kind == .work }
        guard let work = works.first(where: { !$0.isStrides }) ?? works.first else {
            return TrainerText.paceRange(low: workout.paceLow, high: workout.paceHigh)
        }
        let size = work.repeats > 1 ? E.repeated(work.repeats, work.meters) : E.distance(work.meters)
        return E.line([size, TrainerText.paceRange(low: work.paceLow ?? workout.paceLow, high: work.paceHigh ?? workout.paceHigh)])
    }

    static func done(_ runs: [WeeklyClosedRun]) -> WeeklyEmailEntry? {
        let km = runs.reduce(0) { $0 + $1.kilometers }
        guard km > 0 else { return nil }
        let paced = runs.filter { $0.paceSeconds != nil && $0.kilometers > 0 }
        let pacedKm = paced.reduce(0) { $0 + $1.kilometers }
        let pace = pacedKm > 0 ? paced.reduce(0) { $0 + ($1.paceSeconds ?? 0) * $1.kilometers } / pacedKm : nil
        let main = runs.max { $0.kilometers < $1.kilometers }
        return entry(E.doneTitle(km: km, paceSeconds: pace), detail: E.heartRate(main?.heartRate))
    }

    static func strengthDays(planned: [WeeklyStrengthPlanned], done: [WeeklyStrengthActivity], publishedOn: Day) -> [WeeklyEmailStrengthDay] {
        let sessions = planned.sorted { $0.day < $1.day }
        let matches = match(sessions, done)
        return sessions.indices.map { index in
            let session = sessions[index]
            let activity = matches[index]
            let text = activity.map { activity -> String in
                let done = E.strengthDone(seconds: activity.seconds, heartRate: activity.heartRate)
                return activity.day == session.day ? done : E.line([TrainerText.weekdayShort(activity.day), done])
            }
            return WeeklyEmailStrengthDay(
                day: session.day.iso,
                weekday: WeeklyEmailBuilder.clip(WeeklyPublishText.weekday(session.day), C.weekdayLimit),
                source: TrainerStrengthText.sourceName(session.source),
                title: WeeklyEmailBuilder.clip(session.title, C.strengthTitleLimit),
                done: text.map { WeeklyEmailBuilder.clip($0, C.strengthDoneLimit) },
                upcoming: activity == nil && session.day >= publishedOn
            )
        }
    }

    static func match(_ sessions: [WeeklyStrengthPlanned], _ activities: [WeeklyStrengthActivity]) -> [WeeklyStrengthActivity?] {
        var result = [WeeklyStrengthActivity?](repeating: nil, count: sessions.count)
        var spare: [WeeklyStrengthActivity] = []
        for activity in activities.sorted(by: { $0.day < $1.day }) {
            if let index = sessions.indices.first(where: { result[$0] == nil && sessions[$0].day == activity.day }) {
                result[index] = activity
            } else {
                spare.append(activity)
            }
        }
        for activity in spare {
            let open = sessions.indices.filter { result[$0] == nil }
            guard let index = open.min(by: { abs(sessions[$0].day.days(until: activity.day)) < abs(sessions[$1].day.days(until: activity.day)) }) else { break }
            result[index] = activity
        }
        return result
    }

    static func reviewDays(_ report: WeeklyReport, runs: [WeeklyClosedRun], publishedOn: Day) -> [WeeklyReviewDay] {
        report.days.map { day in
            let dayRuns = runs.filter { $0.day == day.day }
            return WeeklyReviewDay(
                weekday: WeeklyReportBuilder.weekdayName(day.day),
                noun: day.name.map(reviewNoun) ?? day.kind.flatMap { WeeklyReportConstants.kindNouns[$0] },
                kind: day.kind.map(reviewKind),
                plannedKm: day.plannedKm,
                doneKm: day.doneKm,
                status: status(day, publishedOn: publishedOn),
                score: dayRuns.compactMap(\.score).max(),
                offTarget: day.offTarget
            )
        }
    }

    static func reviewNoun(_ name: TrainerWorkoutName) -> String {
        name.isPlural ? "o \(name.session)" : name.withArticle
    }

    static func reviewKind(_ kind: SessionKind) -> WeeklyReviewKind {
        switch kind {
        case .easy: .easy
        case .threshold, .intervals: .quality
        case .long: .long
        case .race: .race
        }
    }

    static func strengthCount(_ days: [WeeklyEmailStrengthDay]) -> WeeklyReviewCount? {
        let due = days.filter { !$0.upcoming }
        return due.isEmpty ? nil : WeeklyReviewCount(done: due.filter { $0.done != nil }.count, planned: due.count)
    }

    private static func entry(_ title: String, detail: String?) -> WeeklyEmailEntry {
        WeeklyEmailEntry(
            title: WeeklyEmailBuilder.clip(title, C.entryTitleLimit),
            detail: detail.flatMap { $0.isEmpty ? nil : WeeklyEmailBuilder.clip($0, C.entryDetailLimit) }
        )
    }
}
