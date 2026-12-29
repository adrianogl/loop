public struct DetailedKilometer: Sendable, Equatable, Identifiable {
    public var split: DetailedSplit
    public var zone: Int?
    public var isClimb: Bool
    public var partialMeters: Double?

    public var id: Int { split.km }
}
