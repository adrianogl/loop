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

    static func drawn(_ taps: [CourseEditorTap]) -> [Coordinate] {
        var points = [taps.dropFirst().first?.leg?.points.first ?? taps.first?.point].compactMap { $0 }
        for tap in taps.dropFirst() {
            guard let leg = tap.leg else { break }
            points += leg.points.dropFirst()
        }
        return points
    }

    static func split(_ leg: CourseEditorLeg, at place: Coordinate) -> (first: CourseEditorLeg, second: CourseEditorLeg)? {
        let path = measured(leg.points)
        guard let total = path.last?.distance, let cut = CoursePlane(path).nearest(to: place),
              cut.meters >= C.sameSpotMeters, total - cut.meters >= C.sameSpotMeters else { return nil }
        let middle = Coordinate(lat: cut.lat, lon: cut.lon)
        let before = zip(leg.points, path).filter { $1.distance < cut.meters }.map(\.0)
        let after = zip(leg.points, path).filter { $1.distance > cut.meters }.map(\.0)
        return (CourseEditorLeg(points: before + [middle], isStraight: leg.isStraight), CourseEditorLeg(points: [middle] + after, isStraight: leg.isStraight))
    }

    static func outline(_ sketch: CourseSketch) -> [CoursePoint] {
        let closing = sketch.kind == .loop ? sketch.taps.last?.closing?.points ?? [] : []
        return (drawn(sketch.taps) + closing.dropFirst()).map { CoursePoint(lat: $0.lat, lon: $0.lon) }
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
