import Foundation
import Insights
import LoopCore

extension TrainerModel {
    private typealias T = TrainerEndWeekText

    var endableWeek: TrainerWeek? {
        guard hasActivePlan, let plan else { return nil }
        return TrainerEngine.endableWeek(plan, history: history, today: currentDay)
    }

    var endWeekHint: String? {
        guard let week = endableWeek else { return nil }
        let anchor = WeeklyPublishRule.anchor(closed: week.start.weekStart, lastRun: WeeklyPublishRule.lastRun(plan: plan, closed: week.start.weekStart))
        let minutes = WeeklyPublishStore(defaults: defaults).publishMinutes
        let clock = Calendar.current.dateComponents([.hour, .minute], from: .now)
        let now = (clock.hour ?? 0) * WeeklyPublishConstants.minutesPerHour + (clock.minute ?? 0)
        return T.hint(waitsUntil: anchor.day == currentDay && now < minutes ? minutes : nil)
    }

    func endWeekProposal() async -> TrainerAdjustProposal? {
        guard let current = plan, let source = await closingHistory(current), plan == current,
              let week = TrainerEngine.endableWeek(current, history: source, today: currentDay),
              let after = TrainerEngine.endWeek(current, history: source, today: currentDay, now: .now) else { return nil }
        let open = TrainerEngine.openWorkouts(current, week: week, history: source, today: currentDay)
        let next = after.weeks.first { $0.start == week.start.adding(days: TrainerAdjustConstants.daysPerWeek) }
        let effect = effect(missed: open, before: current, after: after, next: next)
        return TrainerAdjustProposal(
            action: .endWeek(week.start), summary: T.summary(week.number, next: next), scope: nil, rows: open.map(missedRow) + [weekRow(week)], hiddenRows: 0,
            warning: effect.warning, note: effect.note
        )
    }

    func endWeek(_ proposal: TrainerAdjustProposal) async -> Bool {
        guard case .endWeek(let week) = proposal.action else { return false }
        await apply(proposal)
        guard let plan, plan.endedOn == nil else { return false }
        return plan.isEndedByHand(week: week)
    }

    func saveEndWeek(_ start: Day) async {
        guard let week = endableWeek, week.start == start else { return }
        guard await closeWeek(week.start.weekStart, byHand: true) != nil else { return }
        pulse(success: !saveFailed)
        markSeen()
    }

    private func missedRow(_ workout: TrainerWorkout) -> TrainerAdjustRow {
        TrainerAdjustRow(
            day: workout.day, label: TrainerAdjustText.rowLabel(workout.day),
            before: TrainerAdjustCell(title: "\(TrainerText.dayName(workout)) \(TrainerText.distance(workout.totalMeters))", detail: ""),
            after: TrainerAdjustCell(title: T.notDone, detail: "")
        )
    }

    private func weekRow(_ week: TrainerWeek) -> TrainerAdjustRow {
        let start = week.start.weekStart
        let last = start.adding(days: TrainerAdjustConstants.daysPerWeek - 1)
        let done = history.runs.filter { $0.day >= start && $0.day <= last }.map(\.meters).reduce(0, +)
        let planned = weekGroups.first { $0.start == start }?.plannedKilometers.map { $0 * TrainerConstants.metersPerKilometer }
        return TrainerAdjustRow(
            day: week.start, label: T.week(week.number), before: TrainerAdjustCell(title: T.open, detail: ""),
            after: TrainerAdjustCell(title: T.ended, detail: T.kilometers(done: done, planned: planned))
        )
    }

    private func effect(missed: [TrainerWorkout], before: TrainerPlan, after: TrainerPlan, next: TrainerWeek?) -> (warning: TrainerSwapWarning?, note: String?) {
        guard !missed.isEmpty, let next else { return (nil, nil) }
        guard let long = missed.first(where: { $0.kind == .long }), after.skippedLongs[long.day] != nil, before.skippedLongs[long.day] == nil,
              let coming = after.workouts.first(where: { $0.kind == .long && $0.day.isoWeekStart == next.start }) else {
            return (nil, missed.contains { $0.kind == .long } ? nil : T.unchanged(missed))
        }
        return (TrainerSwapWarning(title: T.nextLong(coming.totalMeters, repeats: coming.totalMeters == long.totalMeters), text: ""), nil)
    }
}
