import Foundation

public struct GarminCourseSummary: Sendable, Equatable, Identifiable, Hashable {
    public let id: Int64
    public let name: String
    public let meters: Double?
    public let elevationGain: Double?

    public init(id: Int64, name: String, meters: Double?, elevationGain: Double?) {
        self.id = id
        self.name = name
        self.meters = meters
        self.elevationGain = elevationGain
    }
}

public struct GarminCoursePoint: Sendable, Equatable, Hashable {
    public let latitude: Double
    public let longitude: Double
    public let altitude: Double?
    public let distance: Double

    public init(latitude: Double, longitude: Double, altitude: Double?, distance: Double) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.distance = distance
    }
}
