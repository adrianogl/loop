import Foundation
import LoopCore

public enum TrainerMissedReason: Sendable, Equatable {
    case freeDay
    case replacesEasy
    case repeatedMiss
    case race(meters: Double?)
    case longFirst
}

public struct TrainerMissedFit: Sendable, Equatable, Identifiable {
    public var workout: TrainerWorkout
    public var target: Day
    public var displaced: TrainerWorkout?
    public var reason: TrainerMissedReason
    public var draft: TrainerReorderDraft

    public var id: String { workout.id }
}

public struct TrainerMissedSuggestion: Sendable, Equatable {
    public var missed: [TrainerWorkout]
    public var fit: TrainerMissedFit?
}
