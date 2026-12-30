import LoopCore

public enum SameEffortKind: String, CaseIterable, Sendable, Codable {
    case easy, threshold
}

public enum SameEffortVerdict: String, Sendable, Codable {
    case faster, slower, unclear, insufficient
}

public struct SameEffortRun: Sendable, Equatable, Codable, Identifiable {
    public var activityId: Int64
    public var day: Day
    public var pace: Double
    public var heartRate: Double
    public var calmPace: Double

    public var id: Int64 { activityId }

    public init(activityId: Int64, day: Day, pace: Double, heartRate: Double, calmPace: Double? = nil) {
        self.activityId = activityId
        self.day = day
        self.pace = pace
        self.heartRate = heartRate
        self.calmPace = calmPace ?? pace
    }

    var speed: Double { SameEffortConstants.metersPerKilometer / calmPace }
}

public struct SameEffortTrendPoint: Sendable, Equatable, Codable {
    public var day: Day
    public var pace: Double
}

public struct SameEffortProgress: Sendable, Equatable, Codable {
    public var kind: SameEffortKind
    public var groupSize: Int
    public var referenceHeartRate: Int
    public var beatsPerSpeed: Double?
    public var runs: [SameEffortRun]
    public var trend: [SameEffortTrendPoint]
    public var before: Double?
    public var now: Double?
    public var chance: Double?
    public var verdict: SameEffortVerdict

    public func pace(of run: SameEffortRun) -> Double? {
        beatsPerSpeed.flatMap { paceAtHeartRate(run, reference: referenceHeartRate, beatsPerSpeed: $0) }
    }

    public var isMeasured: Bool { beatsPerSpeed != nil }
    public var missingRuns: Int { max(0, groupSize * 2 - runs.count) }
    public var recentRuns: [SameEffortRun] { runs.suffix(groupSize).reversed() }
}

public struct LongRunFade: Sendable, Equatable, Codable, Identifiable {
    public var activityId: Int64
    public var day: Day
    public var startPace: Double
    public var startHeartRate: Double
    public var endPace: Double
    public var endHeartRate: Double
    public var percent: Double

    public var id: Int64 { activityId }

    public init(activityId: Int64, day: Day, startPace: Double, startHeartRate: Double, endPace: Double, endHeartRate: Double, percent: Double) {
        self.activityId = activityId
        self.day = day
        self.startPace = startPace
        self.startHeartRate = startHeartRate
        self.endPace = endPace
        self.endHeartRate = endHeartRate
        self.percent = percent
    }
}

public struct LongRunEndurance: Sendable, Equatable, Codable {
    public var runs: [LongRunFade]
    public var groupSize: Int
    public var limit: Double
    public var typical: Double?

    public var holds: Bool? { typical.map { $0 <= limit } }
    public var missingRuns: Int { max(0, groupSize - runs.count) }
    public var recentRuns: [LongRunFade] { runs.suffix(groupSize).reversed() }
}

public struct SameEffortReport: Sendable, Equatable, Codable {
    public var progress: [SameEffortProgress]
    public var endurance: LongRunEndurance?

    public static let empty = SameEffortReport(progress: [], endurance: nil)

    public init(progress: [SameEffortProgress], endurance: LongRunEndurance?) {
        self.progress = progress
        self.endurance = endurance
    }

    public var isEmpty: Bool { progress.isEmpty && endurance == nil }

    public subscript(_ kind: SameEffortKind) -> SameEffortProgress? {
        progress.first { $0.kind == kind }
    }
}
