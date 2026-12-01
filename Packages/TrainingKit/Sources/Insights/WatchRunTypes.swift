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
    public var heat: Bool
    public var zone: Int

    public var row: [Int] {
        [kind.rawValue, meters, seconds, slow, fast, ring, terrain.rawValue, rep, reps, heat ? 1 : 0, zone]
    }
}

public struct WatchRunSegment: Sendable, Equatable {
    public var kind: WatchRunSegmentKind
    public var meters: Int

    public var row: [Int] { [kind.rawValue, meters] }
}

public struct WatchRunHeat: Sendable, Equatable {
    public var epoch: Int
    public var delta: Int

    public var row: [Int] { [epoch, delta] }
}

public struct WatchRunPlan: Sendable, Equatable {
    public var version: Int
    public var day: String
    public var label: String
    public var total: Int
    public var steps: [WatchRunStep]
    public var ring: [WatchRunSegment]
    public var heat: [WatchRunHeat]
}

public struct WatchRunHour: Sendable, Equatable {
    public var hour: Int
    public var temperature: Double
    public var dewPoint: Double?
    public var radiation: Double?

    public init(hour: Int, temperature: Double, dewPoint: Double?, radiation: Double? = nil) {
        self.hour = hour
        self.temperature = temperature
        self.dewPoint = dewPoint
        self.radiation = radiation
    }
}

public struct WatchRunHeatBasis: Sendable, Equatable {
    public var hour: Int
    public var appliedShare: Double
    public var fixedSeconds: Int
    public var hotSessions: Int

    public init(hour: Int, appliedShare: Double = 0, fixedSeconds: Int = 0, hotSessions: Int = 0) {
        self.hour = hour
        self.appliedShare = appliedShare
        self.fixedSeconds = fixedSeconds
        self.hotSessions = hotSessions
    }
}

public struct WatchRunInput: Sendable {
    public var day: Day
    public var title: String
    public var workout: TrainerWorkout?
    public var steps: [PlannedStep]
    public var intervals: Bool
    public var course: CourseAdjustment?
    public var forecast: [WatchRunHour]
    public var heat: WatchRunHeatBasis
    public var timeZone: TimeZone

    public init(
        day: Day, title: String = "", workout: TrainerWorkout? = nil, steps: [PlannedStep], intervals: Bool, course: CourseAdjustment? = nil, forecast: [WatchRunHour] = [],
        heat: WatchRunHeatBasis, timeZone: TimeZone = .current
    ) {
        self.day = day
        self.title = title
        self.workout = workout
        self.steps = steps
        self.intervals = intervals
        self.course = course
        self.forecast = forecast
        self.heat = heat
        self.timeZone = timeZone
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
