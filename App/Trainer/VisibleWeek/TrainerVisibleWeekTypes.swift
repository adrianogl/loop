import LoopCore

struct TrainerVisibleWindow: Equatable, Sendable {
    let weekStart: Day
    let last: Day
    let movedDays: Set<Day>

    func contains(_ day: Day) -> Bool {
        day <= last || movedDays.contains(day)
    }
}

struct TrainerNextWeekNotice: Equatable {
    let index: Int
    let start: Day
    let release: String
}

struct TrainerClosedWeek: Equatable {
    let index: Int?
    let start: Day
    let doneMeters: Double
    let plannedMeters: Double?
    let doneWorkouts: Int
    let plannedWorkouts: Int
    let longClosed: Bool?
}
