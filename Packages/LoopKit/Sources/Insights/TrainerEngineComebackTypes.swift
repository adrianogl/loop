import Foundation
import LoopCore

public struct TrainerComeback: Codable, Sendable, Equatable {
    public var start: Day
    public var weeks: Int
    public var emptyWeeks: Int
    public var normalMeters: Double
    public var longMeters: Double

    public init(start: Day, weeks: Int, emptyWeeks: Int, normalMeters: Double, longMeters: Double) {
        self.start = start
        self.weeks = weeks
        self.emptyWeeks = emptyWeeks
        self.normalMeters = normalMeters
        self.longMeters = longMeters
    }
}

enum TrainerComebackFinding: Equatable {
    case unknown
    case none
    case found(TrainerComeback)
}

struct TrainerComebackContext {
    var comeback: TrainerComeback
    var skeleton: TrainerSkeletonContext
    var fatigueWeeks: [Day: Double]
    var cycleStep: Double?
}
