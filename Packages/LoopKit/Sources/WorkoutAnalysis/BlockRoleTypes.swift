public struct BlockTarget: Sendable, Equatable {
    public let onTarget: Int
    public let total: Int
    public let onTargetMeters: Double
    public let meters: Double

    public init(onTarget: Int, total: Int, onTargetMeters: Double, meters: Double) {
        self.onTarget = onTarget
        self.total = total
        self.onTargetMeters = onTargetMeters
        self.meters = meters
    }
}
