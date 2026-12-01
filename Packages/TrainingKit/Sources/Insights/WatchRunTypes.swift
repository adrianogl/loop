import Foundation
import GarminAPI
import TrainingCore
import WorkoutAnalysis

public enum WatchRunStepKind: Int, Sendable, Equatable {
    case warmup = 0
    case steady = 1
    case interval = 2
    case recovery = 3
    case cooldown = 4
    case stride = 5
}

public enum WatchRunSegmentKind: Int, Sendable, Equatable {
    case stage = 0
    case interval = 1
    case jog = 2
}

public enum WatchRunTerrain: Int, Sendable, Equatable {
    case none = 0
    case climb = 1
    case flat = 2
    case descent = 3
}

public struct WatchRunStep: Sendable, Equatable {
    public var kind: WatchRunStepKind
    public var meters: Int
    public var seconds: Int
    public var slow: Int
    public var fast: Int
    public var ring: Int
    public var terrain: WatchRunTerrain
    public var rep: Int
    public var reps: Int
    public var zone: Int

    public var row: [Int] {
        [kind.rawValue, meters, seconds, slow, fast, ring, terrain.rawValue, rep, reps, 0, zone]
    }
}

public struct WatchRunSegment: Sendable, Equatable {
    public var kind: WatchRunSegmentKind
    public var meters: Int

    public var row: [Int] { [kind.rawValue, meters] }
}

public struct WatchRunPlan: Sendable, Equatable {
    public var version: Int
    public var day: String
    public var label: String
    public var total: Int
    public var steps: [WatchRunStep]
    public var ring: [WatchRunSegment]
}

public struct WatchRunInput: Sendable {
    public var day: Day
    public var title: String
    public var workout: TrainerWorkout?
    public var steps: [PlannedStep]
    public var intervals: Bool
    public var course: CourseAdjustment?

    public init(
        day: Day, title: String = "", workout: TrainerWorkout? = nil, steps: [PlannedStep], intervals: Bool, course: CourseAdjustment? = nil
    ) {
        self.day = day
        self.title = title
        self.workout = workout
        self.steps = steps
        self.intervals = intervals
        self.course = course
    }
}

struct WatchRunFlatStep {
    var step: PlannedStep
    var rep: Int
    var reps: Int
    var strides: Bool
}

struct WatchRunZoneSpan {
    var start: Double
    var end: Double
    var kind: TrainerStepKind
    var zone: Int?
}
