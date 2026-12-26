import LoopCore

public struct PlannedRunBlock: Sendable, Equatable {
    public var repeats: Int
    public var meters: Double?
    public var seconds: Double?
}

public enum PlannedRunPause: Sendable, Equatable {
    case standing
    case moving
}

public struct PlannedRun: Sendable, Equatable {
    public var kind: TrainerDayKind?
    public var blocks: [PlannedRunBlock]
    public var pause: PlannedRunPause?
    public var hasStrides: Bool
    public var paces: [PaceBand]
    public var hasHeartRateTarget: Bool

    public var isBlocks: Bool { blocks.contains { $0.repeats > 1 } || pause != nil }

    public var mainMeters: Double? { total(\.meters) }
    public var mainSeconds: Double? { total(\.seconds) }

    private func total(_ size: KeyPath<PlannedRunBlock, Double?>) -> Double? {
        guard !blocks.isEmpty else { return nil }
        return blocks.reduce(0) { sum, block in
            guard let sum, let value = block[keyPath: size] else { return nil }
            return sum + value * Double(block.repeats)
        }
    }
}
