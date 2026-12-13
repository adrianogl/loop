public struct StopPlace: Sendable, Equatable {
    public var activityId: Int64
    public var latitude: Double
    public var longitude: Double

    public init(activityId: Int64, latitude: Double, longitude: Double) {
        self.activityId = activityId
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct CrossingTile: Sendable, Hashable {
    public var row: Int
    public var column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }

    public var key: String { "\(row)_\(column)" }
    public var south: Double { Double(row) * StopCrossingsConstants.tileDegrees }
    public var west: Double { Double(column) * StopCrossingsConstants.tileDegrees }
    public var north: Double { Double(row + 1) * StopCrossingsConstants.tileDegrees }
    public var east: Double { Double(column + 1) * StopCrossingsConstants.tileDegrees }
}
