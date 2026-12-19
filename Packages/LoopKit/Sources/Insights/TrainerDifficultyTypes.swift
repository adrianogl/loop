import Foundation
import LoopCore

public enum TrainerDifficultyBand: String, Sendable, CaseIterable {
    case light
    case moderate
    case hard
    case veryHard
}

public struct TrainerLoad: Sendable, Equatable {
    public var zoneMinutes: [Double]

    public init(zoneMinutes: [Double]) {
        self.zoneMinutes = zoneMinutes
    }

    public var value: Double { TrainerDifficulty.weighted(zoneMinutes) }

    public func minutes(in zone: Int) -> Double {
        zoneMinutes.indices.contains(zone - 1) ? zoneMinutes[zone - 1] : 0
    }
}

public struct TrainerDifficultyReferences: Sendable, Equatable {
    public var run: Double?
    public var week: Double?
    public var weekAverage: Int?
    public var runsWithHeartRate: Int

    public init(run: Double?, week: Double?, weekAverage: Int?, runsWithHeartRate: Int) {
        self.run = run
        self.week = week
        self.weekAverage = weekAverage
        self.runsWithHeartRate = runsWithHeartRate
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
    public var plannedScore: Int?
    public var ran: Bool
    public var done: TrainerLoad?
    public var doneScore: Int?
    public var lighter: TrainerDifficultyComparison?
    public var heavier: TrainerDifficultyComparison?
    public var reason: TrainerDifficultyReason?

    public init(
        planned: TrainerLoad, plannedScore: Int?, ran: Bool = false, done: TrainerLoad? = nil, doneScore: Int? = nil,
        lighter: TrainerDifficultyComparison? = nil, heavier: TrainerDifficultyComparison? = nil, reason: TrainerDifficultyReason? = nil
    ) {
        self.planned = planned
        self.plannedScore = plannedScore
        self.ran = ran
        self.done = done
        self.doneScore = doneScore
        self.lighter = lighter
        self.heavier = heavier
        self.reason = reason
    }

    public var hasHeartRate: Bool { done != nil }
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
    public var plannedScore: Int?
    public var isToday: Bool

    public var id: String { day.iso }

    public init(day: Day, state: TrainerWeekDayState, kind: TrainerDayKind?, score: Int?, plannedScore: Int?, isToday: Bool) {
        self.day = day
        self.state = state
        self.kind = kind
        self.score = score
        self.plannedScore = plannedScore
        self.isToday = isToday
    }
}

public struct TrainerWeekDifficulty: Sendable, Equatable {
    public var score: Int?
    public var plannedScore: Int?
    public var average: Int?
    public var days: [TrainerWeekDifficultyDay]

    public init(score: Int?, plannedScore: Int?, average: Int?, days: [TrainerWeekDifficultyDay]) {
        self.score = score
        self.plannedScore = plannedScore
        self.average = average
        self.days = days
    }

    public var hasDoneDays: Bool { days.contains { $0.state == .done } }

    public var strongDays: [TrainerWeekDifficultyDay] {
        days.filter { ($0.score ?? 0) > TrainerDifficultyConstants.moderateMax }
    }

    public var heavierThanPlanned: [TrainerWeekDifficultyDay] {
        days.filter { day in
            guard day.state == .done, let score = day.score, let planned = day.plannedScore else { return false }
            return score - planned >= TrainerDifficultyConstants.reasonGap
        }
    }
}
