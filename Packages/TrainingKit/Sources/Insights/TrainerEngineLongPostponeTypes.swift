import Foundation
import TrainingCore

public struct TrainerLongPostpone: Sendable, Equatable {
    public var from: Day
    public var to: Day

    public init(from: Day, to: Day) {
        self.from = from
        self.to = to
    }
}
