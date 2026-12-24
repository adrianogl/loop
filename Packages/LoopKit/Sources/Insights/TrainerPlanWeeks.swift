import LoopCore

extension TrainerPlan {
    public func week(displayedFrom start: Day) -> TrainerWeek? {
        weeks.first { $0.start == start.mainISOWeekStart }
    }

    public func week(covering day: Day) -> TrainerWeek? {
        weeks.first { $0.start == day.isoWeekStart }
    }

    public func plannedMetersByWeek(startingOn start: WeekStart = .current) -> [Day: Double] {
        guard start != .monday else {
            return Dictionary(weeks.map { ($0.start, $0.plannedMeters) }, uniquingKeysWith: { first, _ in first })
        }
        return Dictionary(grouping: workouts) { $0.day.weekStart(startingOn: start) }
            .mapValues { $0.reduce(0) { $0 + $1.totalMeters } }
    }
}
