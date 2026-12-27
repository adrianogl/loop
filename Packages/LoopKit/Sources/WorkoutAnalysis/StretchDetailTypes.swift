public struct StretchDetail: Equatable, Sendable {
    public var cadence: Double?
    public var strideMeters: Double?
    public var stanceMilliseconds: Double?
    public var paces: [Double]
    public var heartRates: [Double]
    public var pauseHeartRate: PauseHeartRate?

    public init(
        cadence: Double? = nil, strideMeters: Double? = nil, stanceMilliseconds: Double? = nil, paces: [Double] = [], heartRates: [Double] = [],
        pauseHeartRate: PauseHeartRate? = nil
    ) {
        self.cadence = cadence
        self.strideMeters = strideMeters
        self.stanceMilliseconds = stanceMilliseconds
        self.paces = paces
        self.heartRates = heartRates
        self.pauseHeartRate = pauseHeartRate
    }
}

public struct PauseHeartRate: Equatable, Sendable {
    public var from: Int
    public var to: Int

    public init(from: Int, to: Int) {
        self.from = from
        self.to = to
    }
}
