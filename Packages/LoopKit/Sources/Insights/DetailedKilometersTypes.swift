public enum DetailedSegment: Sendable, Equatable {
    case warmup, work, cooldown
}

public struct DetailedKilometer: Sendable, Equatable, Identifiable {
    public var split: DetailedSplit
    public var segment: DetailedSegment?
    public var zone: Int?
    public var hasBreak: Bool
    public var isClimb: Bool

    public var id: Int { split.km }
}
