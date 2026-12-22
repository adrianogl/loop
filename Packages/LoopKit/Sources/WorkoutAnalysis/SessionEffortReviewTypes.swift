import FITReader
import LoopCore

public enum SessionEffortKind: Sendable, Equatable {
    case continuous, equalBlocks, differentBlocks, shortRepeats
}

public enum SessionEffortPaceTrend: Sendable, Equatable {
    case same, slightlySlower, slower, slightlyFaster, faster
}

public enum SessionEffortHeartRateTrend: Sendable, Equatable {
    case same, higher, lower
}

public struct SessionEffortSide: Sendable, Equatable {
    public let ordinal: Int
    public let paceSeconds: Double
    public let heartRate: Int?
}

public struct SessionEffortComparison: Sendable, Equatable {
    public let first: SessionEffortSide
    public let last: SessionEffortSide
    public let pace: SessionEffortPaceTrend
    public let heartRate: SessionEffortHeartRateTrend?
    public let steadyBetween: Bool

    public var paceDelta: Int { Int(last.paceSeconds.rounded()) - Int(first.paceSeconds.rounded()) }

    public var heartRateDelta: Int? {
        guard let from = first.heartRate, let to = last.heartRate else { return nil }
        return to - from
    }
}

public struct SessionEffortGroup: Sendable, Equatable {
    public let completed: Int
    public let total: Int
    public let size: StepDuration
    public let target: StepTarget
    public let zone: Int?
    public let paceSeconds: Double
    public let heartRate: Int?
    public let status: BlockStatus
    public let onTarget: Int
    public let sameStatus: Bool
}

public struct SessionEffortPoint: Sendable, Equatable {
    public let x: Double
    public let value: Double
}

public struct SessionEffortBand: Sendable, Equatable {
    public let from: Double
    public let to: Double
    public let low: Double
    public let high: Double?
}

public enum SessionEffortMarkKind: Sendable, Equatable {
    case kilometer, lastPart, block
}

public struct SessionEffortMark: Sendable, Equatable {
    public let kind: SessionEffortMarkKind
    public let ordinal: Int
    public let meters: Double
    public let from: Double
    public let to: Double
    public let paceSeconds: Double
    public let heartRate: Int?

    public init(kind: SessionEffortMarkKind, ordinal: Int, meters: Double, from: Double, to: Double, paceSeconds: Double, heartRate: Int?) {
        self.kind = kind
        self.ordinal = ordinal
        self.meters = meters
        self.from = from
        self.to = to
        self.paceSeconds = paceSeconds
        self.heartRate = heartRate
    }
}

public struct SessionEffortChart: Sendable, Equatable {
    public let end: Double
    public let meters: Double
    public let heartRate: [SessionEffortPoint]
    public let pace: [[SessionEffortPoint]]
    public let heartRateBands: [SessionEffortBand]
    public let paceBands: [SessionEffortBand]
    public let marks: [SessionEffortMark]

    public func mark(at x: Double) -> SessionEffortMark? {
        marks.first { x >= $0.from && x < $0.to }
    }
}

public struct SessionEffortTargetTime: Sendable, Equatable {
    public let below: Double
    public let inside: Double
    public let above: Double

    public var total: Double { below + inside + above }
}

public struct SessionEffortReview: Sendable, Equatable {
    public let kind: SessionEffortKind
    public let planned: Bool
    public let onlyShortRepeats: Bool
    public let comparison: SessionEffortComparison?
    public let groups: [SessionEffortGroup]
    public let completed: Int
    public let total: Int
    public let targeted: Int
    public let onTarget: Int
    public let target: StepTarget?
    public let targetZone: Int?
    public let chart: SessionEffortChart
    public let targetTime: SessionEffortTargetTime?
}

struct SessionEffortBlock {
    let block: WorkoutBlock
    let ordinal: Int
    let start: Double
    let end: Double
    let zone: Int?
    let heartRateRange: (low: Int, high: Int?)?

    var completed: Bool { block.status != .incomplete && block.status != .notExecuted && block.seconds > 0 && block.distance > 0 }
    var executed: Bool { block.status != .notExecuted && block.seconds > 0 && block.distance > 0 }
    var paceSeconds: Double { block.seconds / block.distance * AnalysisConstants.metersPerKilometer }
    var target: StepTarget { block.prescribed?.target ?? .open }
}

struct SessionEffortSlice {
    let start: Double
    let x: Double
    let seconds: Double
    let distance: Double
    let meters: Double
    let heartRate: Int?
    let moving: Bool
}
