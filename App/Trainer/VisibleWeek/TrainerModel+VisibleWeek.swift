import Insights
import LoopCore

extension TrainerModel {
    private typealias C = TrainerVisibleWeekConstants

    func reloadPublishedWeek() {
        let stored = WeeklyPublishStore(defaults: defaults).publishedWeek()
        guard stored != publishedWeek else { return }
        publishedWeek = stored
    }

    var releasedWeekStart: Day {
        let released = TrainerSendWindow.weekStart(today: currentDay, published: publishedWeek)
        let today = currentDay.isoWeekStart
        guard hasActivePlan, plan?.isEndedByHand(week: today) == true else { return released }
        return max(released, today.adding(days: C.daysPerWeek).weekStart)
    }

    var visibleReferenceDay: Day {
        max(currentDay, releasedWeekStart.mainISOWeekStart)
    }

    var visibleWindow: TrainerVisibleWindow {
        let first = plan?.workouts.map(\.day).min()?.weekStart
        let start = max(releasedWeekStart, first ?? releasedWeekStart)
        let last = start.adding(days: C.daysPerWeek - 1)
        let nextWeek = last.adding(days: 1)
        let moved = (plan?.movedWorkouts.filter { $0.from <= last }.map(\.to) ?? [])
            + (plan?.postponedLongs.filter { $0 <= last }.map { $0.adding(days: 1) } ?? [])
        return TrainerVisibleWindow(weekStart: start, last: last, movedDays: Set(moved.filter { $0 >= nextWeek }))
    }

    var showsPlannedInMonth: Bool {
        !hasActivePlan || cycleEnded
    }

    var plannedMonthRows: [TrainerDayRow] {
        guard isLoaded, hasActivePlan, !cycleEnded else { return [] }
        let today = currentDay
        return visibleWorkouts
            .filter { $0.day >= today }
            .sorted { $0.day < $1.day }
            .compactMap { row(for: $0.id) }
            .filter { $0.hasPendingRun || !$0.pendingStrength.isEmpty }
    }

    func previewLines(_ changes: [TrainerChange]) -> [String] {
        let visible = visibleChanges(changes)
        let lines = TrainerText.previewLines(visible)
        guard visible.count < changes.count else { return lines }
        return lines + [lines.isEmpty ? TrainerVisibleWeekText.hiddenRequest : TrainerVisibleWeekText.hiddenRows]
    }

    func isVisible(_ day: Day) -> Bool {
        !hasActivePlan || visibleWindow.contains(day)
    }

    var visibleWorkouts: [TrainerWorkout] {
        guard hasActivePlan else { return activeWorkouts }
        let window = visibleWindow
        return activeWorkouts.filter { window.contains($0.day) }
    }

    func visibleRow(for iso: String) -> TrainerDayRow? {
        row(for: iso).flatMap { isVisible($0.workout.day) ? $0 : nil }
    }

    func isHiddenDay(_ iso: String) -> Bool {
        row(for: iso).map { !isVisible($0.workout.day) } ?? false
    }

    var visibleWeek: TrainerWeek? { plan?.week(covering: visibleReferenceDay) }

    var lastClosedStart: Day {
        releasedWeekStart.adding(days: -C.daysPerWeek)
    }

    var hasStartedReleasedWeek: Bool {
        let first = releasedWeekStart
        return history.runs.contains { $0.day >= first } || history.strength.contains { $0.day >= first }
    }

    var closedWeek: TrainerClosedWeek? { closedWeek(lastClosedStart) }

    func closedWeek(_ start: Day) -> TrainerClosedWeek? {
        guard hasActivePlan, let plan = shownPlan, let group = weekGroups.first(where: { $0.start == start }) else { return nil }
        let week = plan.week(displayedFrom: start)
        let last = start.adding(days: C.daysPerWeek - 1)
        let runs = group.rows.filter { $0.workout.kind != .off && $0.hosted == nil }
        return TrainerClosedWeek(
            index: week?.number, start: start,
            doneMeters: history.runs.filter { $0.day >= start && $0.day <= last }.map(\.meters).reduce(0, +),
            plannedMeters: group.plannedKilometers.map { $0 * TrainerConstants.metersPerKilometer },
            doneWorkouts: runs.filter { SidebarConstants.doneKinds.contains($0.status) }.count, plannedWorkouts: runs.count,
            longClosed: week.flatMap { TrainerEngine.scoreboard(plan: plan, history: history, week: $0.index)?.longClosed }
        )
    }

    var cycleCells: [TrainerWeekCell] {
        let day = visibleReferenceDay
        return weekCells.filter { cell in cell.start.map { $0 <= day } ?? false }.reversed()
    }

    func isHiddenWeek(_ cell: TrainerWeekCell) -> Bool {
        guard hasActivePlan, let start = cell.start else { return false }
        return !visibleWindow.contains(start)
    }

    func visibleChanges(_ changes: [TrainerChange]) -> [TrainerChange] {
        guard hasActivePlan, let plan else { return changes }
        let window = visibleWindow
        return changes.filter { change in
            if let day = change.day { return window.contains(day) }
            guard let index = change.weekIndex, let week = plan.weeks.first(where: { $0.index == index }) else { return true }
            return window.contains(week.start)
        }
    }

    func visibleVersion(_ version: TrainerVersion) -> TrainerVersion {
        var visible = version
        visible.changes = visibleChanges(version.changes)
        return visible
    }
}
