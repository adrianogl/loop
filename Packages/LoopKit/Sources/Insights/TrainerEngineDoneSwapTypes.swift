import Foundation
import LoopCore

public enum TrainerDoneChoice: Hashable, Sendable {
    case workout(TrainerReorderSource)
    case extra

    public var source: TrainerReorderSource? {
        if case .workout(let source) = self { source } else { nil }
    }
}

public struct TrainerDoneOption: Sendable, Equatable, Identifiable {
    public var source: TrainerReorderSource
    public var workout: TrainerWorkout

    public var id: TrainerReorderSource { source }
}

public struct TrainerDoneSwap: Sendable, Equatable, Identifiable {
    public var day: Day
    public var choice: TrainerDoneChoice
    public var done: TrainerWorkout?
    public var replaced: TrainerWorkout?
    public var target: Day?
    public var longMove: Day?
    public var draft: TrainerReorderDraft

    public var id: String { day.iso }
}
