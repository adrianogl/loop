public struct CoursePathPoint: Equatable, Sendable {
    public let lat: Double
    public let lon: Double
    public let meters: Double
    public let isSample: Bool

    public init(lat: Double, lon: Double, meters: Double, isSample: Bool = false) {
        self.lat = lat
        self.lon = lon
        self.meters = meters
        self.isSample = isSample
    }
}
