import Foundation

private typealias C = RouteMatchConstants

public enum RouteMatch {
    public static func laps(in route: [RoutePoint]) -> LapDetection {
        let cumulative = distances(route)
        guard route.count > 1, let total = cumulative.last else {
            return LapDetection(approach: nil, laps: [], repeated: false, similar: true)
        }
        let whole = LapDetection(approach: nil, laps: [RouteSpan(start: 0, end: max(route.count - 1, 0), meters: total)], repeated: false, similar: true)
        for candidate in route.indices {
            guard total - cumulative[candidate] >= C.minimumLapMeters else { break }
            guard let first = passages(of: candidate, route: route, cumulative: cumulative).first else { continue }
            let anchor = (candidate...first)
                .filter { cumulative[first] - cumulative[$0] >= C.minimumLapMeters }
                .min { meters(route[$0], route[first]) < meters(route[$1], route[first]) } ?? candidate
            let passages = passages(of: anchor, route: route, cumulative: cumulative)
            guard !passages.isEmpty else { continue }
            let ends = [anchor] + passages
            let laps = zip(ends, ends.dropFirst()).map { RouteSpan(start: $0, end: $1, meters: cumulative[$1] - cumulative[$0]) }
            let approach = anchor > 0 ? RouteSpan(start: 0, end: anchor, meters: cumulative[anchor]) : nil
            return LapDetection(approach: approach, laps: laps, repeated: true, similar: similar(laps))
        }
        return whole
    }

    public static func matches(route: [RoutePoint], course: [RoutePoint]) -> Bool {
        guard let start = route.first, let courseStart = course.first, course.count > 1 else { return false }
        let startDistance = isLoop(course) ? distance(start, toTrack: course) : meters(start, courseStart)
        guard startDistance < C.startToleranceMeters else { return false }
        let onTrack = route.filter { distance($0, toTrack: course) < C.trackToleranceMeters }.count
        return Double(onTrack) >= C.onTrackShare * Double(route.count)
    }

    public static func isLoop(_ points: [RoutePoint]) -> Bool {
        guard let first = points.first, let last = points.last, points.count > 1 else { return false }
        return meters(first, last) < C.loopCloseMeters
    }

    private static func passages(of anchor: Int, route: [RoutePoint], cumulative: [Double]) -> [Int] {
        var result: [Int] = []
        var from = anchor
        var index = anchor + 1
        while index < route.count {
            guard cumulative[index] - cumulative[from] >= C.minimumLapMeters, meters(route[anchor], route[index]) < C.passageMeters else {
                index += 1
                continue
            }
            var closest = index
            while closest + 1 < route.count, meters(route[anchor], route[closest + 1]) < meters(route[anchor], route[closest]) {
                closest += 1
            }
            result.append(closest)
            from = closest
            index = closest + 1
        }
        return result
    }

    private static func similar(_ laps: [RouteSpan]) -> Bool {
        guard !laps.isEmpty else { return true }
        let mean = laps.reduce(0.0) { $0 + $1.meters } / Double(laps.count)
        return laps.allSatisfy { abs($0.meters - mean) <= C.similarLapShare * mean }
    }

    private static func distances(_ route: [RoutePoint]) -> [Double] {
        var total = 0.0
        return route.indices.map { index in
            if index > 0 { total += meters(route[index - 1], route[index]) }
            return total
        }
    }

    private static func meters(_ a: RoutePoint, _ b: RoutePoint) -> Double {
        haversine((a.lat, a.lon), (b.lat, b.lon))
    }

    private static func distance(_ point: RoutePoint, toTrack track: [RoutePoint]) -> Double {
        let projection = PlaneProjection(lat: point.lat, lon: point.lon)
        let origin = PlanePoint(x: 0, y: 0)
        return zip(track, track.dropFirst()).reduce(Double.infinity) { best, pair in
            let start = projection.plane(lat: pair.0.lat, lon: pair.0.lon)
            let end = projection.plane(lat: pair.1.lat, lon: pair.1.lon)
            return min(best, PlaneProjection.foot(of: origin, from: start, to: end).offset)
        }
    }
}
