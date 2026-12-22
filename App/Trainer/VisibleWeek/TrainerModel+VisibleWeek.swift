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
        TrainerSendWindow.weekStart(today: currentDay, published: publishedWeek)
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

    var calendarLast: Day? {
        hasActivePlan && !cycleEnded ? visibleWindow.last : nil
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

    var visibleWeekIndex: Int? {
        let day = visibleReferenceDay
        return plan?.weeks.first { $0.start <= day && day < $0.start.adding(days: C.daysPerWeek) }?.index
    }

    var nextWeekNotice: TrainerNextWeekNotice? {
        guard hasActivePlan, !cycleEnded, let plan else { return nil }
        let start = visibleWindow.weekStart
        let next = start.adding(days: C.daysPerWeek)
        guard let index = plan.week(displayedFrom: next)?.index else { return nil }
        let anchor = WeeklyPublishRule.anchor(closed: start, lastRun: publishLastRun(closed: start))
        let minutes = WeeklyPublishStore(defaults: defaults).publishMinutes
        return TrainerNextWeekNotice(
            index: index, start: next, release: TrainerVisibleWeekText.release(anchor, today: currentDay, minutes: minutes)
        )
    }

    var closedWeek: TrainerClosedWeek? {
        let start = currentDay.weekStart
        guard hasActivePlan, let plan, releasedWeekStart > start, let group = weekGroups.first(where: { $0.start == start }) else { return nil }
        let index = plan.week(displayedFrom: start)?.index
        let last = start.adding(days: C.daysPerWeek - 1)
        let runs = group.rows.filter { $0.workout.kind != .off && $0.hosted == nil }
        return TrainerClosedWeek(
            index: index, start: start,
            doneMeters: history.runs.filter { $0.day >= start && $0.day <= last }.map(\.meters).reduce(0, +),
            plannedMeters: group.plannedKilometers.map { $0 * TrainerConstants.metersPerKilometer },
            doneWorkouts: runs.filter { SidebarConstants.doneKinds.contains($0.status) }.count, plannedWorkouts: runs.count,
            longClosed: index.flatMap { TrainerEngine.scoreboard(plan: plan, history: history, week: $0)?.longClosed }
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
