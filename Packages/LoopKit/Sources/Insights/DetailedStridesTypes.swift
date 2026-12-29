public struct DetailedStrides: Sendable, Equatable {
    public var count: Int
    public var meters: Double?
    public var paceSeconds: Double?
    public var maxHeartRate: Double?
    public var isHills: Bool

    public init(count: Int, meters: Double?, paceSeconds: Double?, maxHeartRate: Double?, isHills: Bool = false) {
        self.count = count
        self.meters = meters
        self.paceSeconds = paceSeconds
        self.maxHeartRate = maxHeartRate
        self.isHills = isHills
    }
}

struct RunBeforeStrides {
    let endSeconds: Double
    let meters: Double
    let seconds: Double
    let heartRate: Double?
    let strides: DetailedStrides
}
