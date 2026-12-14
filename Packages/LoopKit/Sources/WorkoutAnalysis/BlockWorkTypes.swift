public struct BlockWork: Sendable, Equatable {
    public var blocks: [WorkoutBlock]
    public var pace: WorkPace
    public var heartRate: Double?
    public var meters: Double
    public var prescribedMeters: Double?

    public init(blocks: [WorkoutBlock], pace: WorkPace, heartRate: Double?, meters: Double, prescribedMeters: Double?) {
        self.blocks = blocks
        self.pace = pace
        self.heartRate = heartRate
        self.meters = meters
        self.prescribedMeters = prescribedMeters
    }

    public var paceSeconds: Double { pace.pace }
    public var active: [WorkoutBlock] { blocks.filter { $0.kind == .active } }
}
