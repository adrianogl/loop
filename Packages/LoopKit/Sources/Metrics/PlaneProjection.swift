import Foundation

public struct PlaneProjection: Sendable {
    static let metersPerDegree = RaceConstants.earthRadiusMeters * .pi / 180

    private let lat: Double
    private let lon: Double
    private let eastScale: Double

    public init(lat: Double, lon: Double) {
        self.lat = lat
        self.lon = lon
        eastScale = Self.metersPerDegree * cos(lat * .pi / 180)
    }

    public func plane(lat: Double, lon: Double) -> PlanePoint {
        PlanePoint(x: (lon - self.lon) * eastScale, y: (lat - self.lat) * Self.metersPerDegree)
    }

    public static func foot(of point: PlanePoint, from start: PlanePoint, to end: PlanePoint) -> PlaneFoot {
        let east = end.x - start.x
        let north = end.y - start.y
        let squared = east * east + north * north
        let fraction = squared > 0 ? min(max(((point.x - start.x) * east + (point.y - start.y) * north) / squared, 0), 1) : 0
        let offset = hypot(start.x + fraction * east - point.x, start.y + fraction * north - point.y)
        return PlaneFoot(fraction: fraction, offset: offset)
    }
}
