import Foundation
import TrainingCore

public struct TrainerWorkoutMove: Codable, Sendable, Equatable {
    public var from: Day
    public var to: Day
    public var kind: TrainerDayKind

    public init(from: Day, to: Day, kind: TrainerDayKind) {
        self.from = from
        self.to = to
        self.kind = kind
    }
}

public struct TrainerMoveTarget: Sendable, Equatable {
    public var day: Day
    public var kind: TrainerDayKind
    public var title: String
    public var available: Bool

    public init(day: Day, kind: TrainerDayKind, title: String, available: Bool) {
        self.day = day
        self.kind = kind
        self.title = title
        self.available = available
    }
}
