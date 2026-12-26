import LoopCore

struct PlannedForecast: Equatable {
    let time: RunTimeRange?
    let hasRests: Bool
    let heartRate: ClosedRange<Int>?
    let progression: PlannedProgression?
    let repeatSize: PlannedRepeatSize?
    let aerobicEffect: ClosedRange<Double>?
    let load: Int?
    let goal: PlannedGoalGap?
}

struct PlannedProgression: Equatable {
    let first: Double
    let last: Double
}

enum PlannedRepeatSize: Equatable {
    case meters(Double)
    case seconds(Double)
}

struct PlannedGoalGap: Equatable {
    let kilometers: Double
    let paceSeconds: Double
    let gap: Int?
}
