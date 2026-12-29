import FITReader
import GarminAPI

enum CourseEditorGeometry {
    private typealias C = CourseEditorConstants

    static func measured(_ points: [Coordinate]) -> [GarminCoursePoint] {
        GarminCourses.measured(points.map { ($0.lat, $0.lon, nil) })
    }

    static func meters(_ from: Coordinate, _ to: Coordinate) -> Double {
        measured([from, to]).last?.distance ?? 0
    }

    static func joined(_ route: [Coordinate], from start: Coordinate?, to end: Coordinate?) -> [Coordinate]? {
        var points = route.filter { $0.lat.isFinite && $0.lon.isFinite }
        if let start {
            if let first = points.first, meters(first, start) <= C.joinMeters { points.removeFirst() }
            points.insert(start, at: 0)
        }
        points = points.reduce(into: []) { result, point in
            if let last = result.last, meters(last, point) < C.sameSpotMeters { return }
            result.append(point)
        }
        if let end {
            if points.count > 1, let last = points.last, meters(last, end) <= C.joinMeters { points.removeLast() }
            points.append(end)
        }
        guard points.count > 1, (measured(points).last?.distance ?? 0) >= C.sameSpotMeters else { return nil }
        return points
    }
}
