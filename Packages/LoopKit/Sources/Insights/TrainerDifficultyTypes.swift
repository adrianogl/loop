import Foundation
import LoopCore

public enum TrainerIntensity: Int, Sendable, CaseIterable, Comparable {
    case light
    case moderate
    case hard

    public static func < (lhs: TrainerIntensity, rhs: TrainerIntensity) -> Bool { lhs.rawValue < rhs.rawValue }
}

public struct TrainerLoad: Sendable, Equatable {
    public var zoneMinutes: [Double]

    public init(zoneMinutes: [Double]) {
        self.zoneMinutes = zoneMinutes
    }

    public var value: Double { TrainerDifficulty.weighted(zoneMinutes) }
    public var totalMinutes: Double { zoneMinutes.reduce(0, +) }
    public var intensity: TrainerIntensity { TrainerDifficulty.intensity(self) }

    public func minutes(in zone: Int) -> Double {
        zoneMinutes.indices.contains(zone - 1) ? zoneMinutes[zone - 1] : 0
    }

    public func minutes(from zone: Int) -> Double {
        (zone...max(zone, zoneMinutes.count)).reduce(0) { $0 + minutes(in: $1) }
    }
}

public struct TrainerDifficultyComparison: Sendable, Equatable {
    public var workout: TrainerWorkout
    public var score: Int

    public init(workout: TrainerWorkout, score: Int) {
        self.workout = workout
        self.score = score
    }
}

public struct TrainerDifficultyReason: Sendable, Equatable {
    public var zone: Int
    public var doneMinutes: Int
    public var plannedMinutes: Int

    public init(zone: Int, doneMinutes: Int, plannedMinutes: Int) {
        self.zone = zone
        self.doneMinutes = doneMinutes
        self.plannedMinutes = plannedMinutes
    }
}

public struct TrainerWorkoutDifficulty: Sendable, Equatable {
    public var planned: TrainerLoad
    public var plannedScore: Int
    public var ran: Bool
    public var done: TrainerLoad?
    public var doneScore: Int?
    public var longestOfWeek: Bool
    public var lighter: TrainerDifficultyComparison?
    public var heavier: TrainerDifficultyComparison?
    public var reason: TrainerDifficultyReason?

    public init(
        planned: TrainerLoad, plannedScore: Int, ran: Bool = false, done: TrainerLoad? = nil, doneScore: Int? = nil, longestOfWeek: Bool = false,
        lighter: TrainerDifficultyComparison? = nil, heavier: TrainerDifficultyComparison? = nil, reason: TrainerDifficultyReason? = nil
    ) {
        self.planned = planned
        self.plannedScore = plannedScore
        self.ran = ran
        self.done = done
        self.doneScore = doneScore
        self.longestOfWeek = longestOfWeek
        self.lighter = lighter
        self.heavier = heavier
        self.reason = reason
    }

    public var hasHeartRate: Bool { done != nil }
    public var plannedIntensity: TrainerIntensity { planned.intensity }
    public var doneIntensity: TrainerIntensity? { done?.intensity }
}

public enum TrainerWeekDayState: Sendable, Equatable {
    case done
    case upcoming
    case missed
    case rest
}

public struct TrainerWeekDifficultyDay: Sendable, Equatable, Identifiable {
    public var day: Day
    public var state: TrainerWeekDayState
    public var kind: TrainerDayKind?
    public var score: Int?
    public var intensity: TrainerIntensity?
    public var plannedIntensity: TrainerIntensity?
    public var isToday: Bool
    public var plannedScore: Int?
    public var doneScore: Int?
    public var name: TrainerWorkoutName?

    public var id: String { day.iso }

    public init(day: Day, state: TrainerWeekDayState, kind: TrainerDayKind?, score: Int?, intensity: TrainerIntensity?, plannedIntensity: TrainerIntensity? = nil, isToday: Bool, plannedScore: Int? = nil, doneScore: Int? = nil, name: TrainerWorkoutName? = nil) {
        self.day = day
        self.state = state
        self.kind = kind
        self.score = score
        self.intensity = intensity
        self.plannedIntensity = plannedIntensity
        self.isToday = isToday
        self.plannedScore = plannedScore
        self.doneScore = doneScore
        self.name = name
    }
}

public struct TrainerWeekDifficulty: Sendable, Equatable {
    public var score: Int
    public var plannedScore: Int?
    public var average: Int?
    public var days: [TrainerWeekDifficultyDay]

    public init(score: Int, plannedScore: Int?, average: Int?, days: [TrainerWeekDifficultyDay]) {
        self.score = score
        self.plannedScore = plannedScore
        self.average = average
        self.days = days
    }
}
