import Foundation
import Insights
import LoopCore

enum PlanChangeEmailBuilder {
    private typealias C = PlanChangeEmailConstants

    static func email(
        before: [TrainerWorkout], after: TrainerPlan, versions: [TrainerVersion], kind explicit: PlanChangeKind?, today: Day, now: Date,
        timeZone: TimeZone = .current, isVisible: (Day) -> Bool = { _ in true }, id: (() -> UUID)? = nil
    ) -> PlanChangeEmail? {
        guard after.endedOn == nil else { return nil }
        let eventful = versions.compactMap { version in kind(version).map { (version, $0) } }.last
        guard let kind = explicit ?? eventful?.1 else { return nil }
        let changes = changes(before: before, after: after.workouts, from: today).filter { Day(iso: $0.day).map(isVisible) ?? true }
        guard !changes.isEmpty else { return nil }
        let source = explicit == nil ? eventful?.0 : versions.last
        return PlanChangeEmail(
            eventId: (id?() ?? PlanChangeEventId.make(plan: after, version: versions.last)).uuidString, occurredAt: occurredAt(now, timeZone: timeZone), kind: kind,
            reason: reason(source, kind: kind), planLabel: planLabel(after, today: today), changes: changes
        )
    }

    static func kind(_ version: TrainerVersion) -> PlanChangeKind? {
        switch version.trigger {
        case .created: .newPlan
        case .weekEnded: TrainerText.signalReason(version) == nil ? nil : .signals
        case .workout, .weekRevisited: .signals
        case .readiness: .dayAdjust
        case .request: TrainerEngine.isRulesRefresh(version.trigger) ? nil : .adjustPlan
        case .lightWeek: .adjustPlan
        case .strengthChanged, .longModeChanged, .edited: .manualEdit
        }
    }

    static func changes(before: [TrainerWorkout], after: [TrainerWorkout], from today: Day) -> [PlanChangeDay] {
        let old = byDay(before, from: today)
        let new = byDay(after, from: today)
        let days = Set(old.keys).union(new.keys).sorted()
        let changed: [PlanChangeDay] = days.compactMap { day in
            let previous = old[day]
            let next = new[day]
            if let previous, let next, !contentChanged(previous, next) { return nil }
            return PlanChangeDay(day: day.iso, before: previous.map(workout), after: next.map(workout))
        }
        return Array(changed.prefix(C.changesLimit))
    }

    static func contentChanged(_ old: TrainerWorkout, _ new: TrainerWorkout) -> Bool {
        old.kind != new.kind || old.totalMeters != new.totalMeters || old.steps != new.steps
            || old.paceLow != new.paceLow || old.paceHigh != new.paceHigh
    }

    static func workout(_ workout: TrainerWorkout) -> PlanChangeWorkout {
        PlanChangeWorkout(
            title: clean(workout.title, limit: C.titleLimit) ?? PlanChangeEmailText.fallbackReason(.manualEdit),
            summary: summary(workout).flatMap { clean($0, limit: C.summaryLimit) },
            km: (workout.totalMeters / C.metersPerKilometer * C.kilometerScale).rounded() / C.kilometerScale,
            pace: TrainerText.paceRange(low: workout.paceLow, high: workout.paceHigh).flatMap { clean($0, limit: C.paceLimit) }
        )
    }

    static func summary(_ workout: TrainerWorkout) -> String? {
        let parts = [TrainerChangeNotifierText.detail(workout), TrainerText.stepTimeLine(workout)].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: TrainerText.stepTimeSeparator)
    }

    static func encode(_ email: PlanChangeEmail) -> Data? {
        try? JSONEncoder().encode(email)
    }

    private static func byDay(_ workouts: [TrainerWorkout], from today: Day) -> [Day: TrainerWorkout] {
        let limit = today.adding(days: TrainerEngine.detailDays)
        return Dictionary(
            workouts.filter { $0.day >= today && $0.day < limit && $0.kind != .off && $0.totalMeters > 0 }.map { ($0.day, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private static func reason(_ version: TrainerVersion?, kind: PlanChangeKind) -> String {
        let text = version.map { TrainerText.signalReason($0) ?? $0.summary }
        return text.flatMap { clean($0, limit: C.reasonLimit) } ?? PlanChangeEmailText.fallbackReason(kind)
    }

    private static func planLabel(_ plan: TrainerPlan, today: Day) -> String? {
        guard let week = plan.weeks.first(where: { $0.start <= today && today < $0.start.adding(days: TrainerConstants.weekdayCount) })
        else { return nil }
        guard let number = week.number else { return nil }
        return clean(PlanChangeEmailText.planLabel(week: number, of: plan.weekCount), limit: C.labelLimit)
    }

    private static func occurredAt(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = timeZone
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    private static func clean(_ text: String, limit: Int) -> String? {
        let line = text.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        guard !line.isEmpty else { return nil }
        guard line.count > limit else { return line }
        return String(line.prefix(limit - 1)) + WeeklyPublishConstants.ellipsis
    }
}
