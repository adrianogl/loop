import Foundation

private typealias C = GarminCoursesConstants

public enum GarminCoursesError: Error, Equatable {
    case tooFewPoints
}

public enum GarminCourses {
    struct ListItem: Decodable {
        let courseId: Int64
        let courseName: String?
        let distanceInMeters: Double?
        let elevationGainInMeters: Double?
    }

    struct Detail: Decodable {
        struct Point: Decodable {
            let latitude: Double
            let longitude: Double
            let elevation: Double?
        }

        let courseName: String?
        let geoPoints: [Point]?
    }

    struct Created: Decodable {
        let courseId: Int64
        let courseName: String?
        let distanceMeter: Double?
        let elevationGainMeter: Double?
    }

    public static func list(client: GarminAccountClient) async throws -> [GarminCourseSummary] {
        let items = try JSONDecoder().decode([ListItem].self, from: try await client.get(GarminAccountEndpoints.coursesPath))
        return items.map { GarminCourseSummary(id: $0.courseId, name: $0.courseName ?? "", meters: $0.distanceInMeters, elevationGain: $0.elevationGainInMeters) }
    }

    public static func gpx(client: GarminAccountClient, id: Int64) async throws -> Data {
        gpx(from: try await detail(client: client, id: id))
    }

    public static func points(client: GarminAccountClient, id: Int64) async throws -> [GarminCoursePoint] {
        points(from: try await detail(client: client, id: id))
    }

    public static func create(client: GarminAccountClient, name: String, points: [GarminCoursePoint]) async throws -> GarminCourseSummary {
        let created = try JSONDecoder().decode(Created.self, from: try await client.post(GarminAccountEndpoints.coursesPath, body: payload(name: name, points: points)))
        return GarminCourseSummary(id: created.courseId, name: created.courseName ?? name, meters: created.distanceMeter, elevationGain: created.elevationGainMeter)
    }

    public static func gpxData(name: String, points: [GarminCoursePoint]) -> Data {
        let altitudes = completedAltitudes(points)
        let track = points.enumerated().map { index, point in
            let elevation = altitudes.map { "<ele>\($0[index])</ele>" } ?? ""
            return "<trkpt lat=\"\(point.latitude)\" lon=\"\(point.longitude)\">\(elevation)</trkpt>"
        }
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="trAIning" xmlns="http://www.topografix.com/GPX/1/1"><trk><name>\(escape(name))</name><trkseg>\(track.joined())</trkseg></trk></gpx>
        """
        return Data(xml.utf8)
    }

    public static func measured(_ coordinates: [(latitude: Double, longitude: Double, altitude: Double?)]) -> [GarminCoursePoint] {
        var distance = 0.0
        var previous: (latitude: Double, longitude: Double)?
        return coordinates.map { coordinate in
            if let previous { distance += haversine(previous, (coordinate.latitude, coordinate.longitude)) }
            previous = (coordinate.latitude, coordinate.longitude)
            return GarminCoursePoint(latitude: coordinate.latitude, longitude: coordinate.longitude, altitude: coordinate.altitude, distance: distance)
        }
    }

    static func detail(client: GarminAccountClient, id: Int64) async throws -> Detail {
        try JSONDecoder().decode(Detail.self, from: try await client.get(GarminAccountEndpoints.coursesPath + "/" + String(id)))
    }

    static func points(from detail: Detail) -> [GarminCoursePoint] {
        measured((detail.geoPoints ?? []).map { ($0.latitude, $0.longitude, $0.elevation) })
    }

    static func gpx(from detail: Detail) -> Data {
        gpxData(name: detail.courseName ?? "", points: points(from: detail))
    }

    static func payload(name: String, points: [GarminCoursePoint]) throws -> Data {
        guard points.count >= C.minimumPoints, let first = points.first else { throw GarminCoursesError.tooFewPoints }
        let total = points.last?.distance ?? 0
        let altitudes = completedAltitudes(points)
        let geoPoints: [[String: Any]] = points.enumerated().map { index, point in
            var geoPoint: [String: Any] = ["latitude": point.latitude, "longitude": point.longitude, "distance": point.distance]
            geoPoint["elevation"] = altitudes?[index]
            return geoPoint
        }
        let latitudes = points.map(\.latitude)
        let longitudes = points.map(\.longitude)
        let boundingBox: [String: Any] = [
            "center": ["latitude": (latitudes.min()! + latitudes.max()!) / 2, "longitude": (longitudes.min()! + longitudes.max()!) / 2],
            "lowerLeft": ["latitude": latitudes.min()!, "longitude": longitudes.min()!],
            "upperRight": ["latitude": latitudes.max()!, "longitude": longitudes.max()!],
            "lowerLeftLatIsSet": true,
            "lowerLeftLongIsSet": true,
            "upperRightLatIsSet": true,
            "upperRightLongIsSet": true,
        ]
        let climbs = altitudes.map { zip($0, $0.dropFirst()).map { $1 - $0 } } ?? []
        var startPoint: [String: Any] = ["latitude": first.latitude, "longitude": first.longitude]
        startPoint["elevation"] = altitudes?.first
        let courseLine: [String: Any] = [
            "sortOrder": 1,
            "numberOfPoints": points.count,
            "distanceInMeters": total,
            "bearing": bearing(first, points[points.count - 1]),
            "points": geoPoints,
            "coordinateSystem": C.coordinateSystem,
            "originalCoordinateSystem": C.coordinateSystem,
        ]
        let body: [String: Any] = [
            "courseName": name,
            "openStreetMap": false,
            "matchedToSegments": false,
            "rulePK": C.privateRule,
            "sourceTypeId": C.gpxSource,
            "distanceMeter": total,
            "elevationGainMeter": climbs.filter { $0 > 0 }.reduce(0, +),
            "elevationLossMeter": -climbs.filter { $0 < 0 }.reduce(0, +),
            "startPoint": startPoint,
            "coursePoints": [Any](),
            "boundingBox": boundingBox,
            "hasShareableEvent": false,
            "hasTurnDetectionDisabled": false,
            "activityTypePk": C.runningActivityType,
            "includeLaps": false,
            "courseLines": [courseLine],
            "coordinateSystem": C.coordinateSystem,
            "targetCoordinateSystem": C.coordinateSystem,
            "originalCoordinateSystem": C.coordinateSystem,
            "elevationSource": C.elevationSource,
            "hasPaceBand": false,
            "hasPowerGuide": false,
            "favorite": false,
            "geoPoints": geoPoints,
        ]
        return try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
    }

    static func completedAltitudes(_ points: [GarminCoursePoint]) -> [Double]? {
        let known = points.enumerated().compactMap { index, point in point.altitude.map { (index: index, altitude: $0) } }
        guard let firstKnown = known.first, let lastKnown = known.last else { return nil }
        var next = 0
        return points.enumerated().map { index, point in
            if let altitude = point.altitude { return altitude }
            if index < firstKnown.index { return firstKnown.altitude }
            if index > lastKnown.index { return lastKnown.altitude }
            while known[next + 1].index < index { next += 1 }
            let before = known[next]
            let after = known[next + 1]
            let span = points[after.index].distance - points[before.index].distance
            guard span > 0 else { return before.altitude }
            let fraction = (point.distance - points[before.index].distance) / span
            return before.altitude + (after.altitude - before.altitude) * fraction
        }
    }

    private static func haversine(_ a: (latitude: Double, longitude: Double), _ b: (latitude: Double, longitude: Double)) -> Double {
        let toRadians = Double.pi / 180
        let deltaLatitude = (b.latitude - a.latitude) * toRadians
        let deltaLongitude = (b.longitude - a.longitude) * toRadians
        let h = pow(sin(deltaLatitude / 2), 2) + cos(a.latitude * toRadians) * cos(b.latitude * toRadians) * pow(sin(deltaLongitude / 2), 2)
        return 2 * C.earthRadiusMeters * asin(min(1, sqrt(h)))
    }

    private static func bearing(_ a: GarminCoursePoint, _ b: GarminCoursePoint) -> Double {
        let toRadians = Double.pi / 180
        let latitudeA = a.latitude * toRadians
        let latitudeB = b.latitude * toRadians
        let deltaLongitude = (b.longitude - a.longitude) * toRadians
        let x = sin(deltaLongitude) * cos(latitudeB)
        let y = cos(latitudeA) * sin(latitudeB) - sin(latitudeA) * cos(latitudeB) * cos(deltaLongitude)
        return (atan2(x, y) * 180 / Double.pi + 360).truncatingRemainder(dividingBy: 360)
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }
}
