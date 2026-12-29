import Foundation
import GarminAPI
import Metrics

extension CourseRouteDrawing {
    private typealias C = CourseConstants

    init(_ resolved: ResolvedCourse) {
        let points = CourseResolver.measured(resolved.course)
        let route = resolved.route
        let length = points.last?.distance ?? 0
        let coversCourse = route.reach >= length - C.reachSlackMeters
        let segments = CourseSegments.segments(profile: CourseResolver.profile(resolved.course), route: route)
        let legs = Self.altitudeLegs(points.filter { $0.altitude != nil }, route: route)

        used = coversCourse ? points : Self.clipped(points, from: 0, to: route.reach)
        rest = coversCourse ? [] : Self.clipped(points, from: route.reach, to: length)
        self.segments = segments
        usedSegments = Self.usedSegments(segments, route: route)
        let endsApart = resolved.course.kind == .pointToPoint
        turn = endsApart ? nil : route.legs.first { $0.role == .out && ($0.startMeters == 0 || $0.to >= C.minimumMarkedTurnMeters) }.flatMap { Self.point(at: $0.to, points) }
        finish = endsApart && !route.legs.isEmpty ? points.last : nil
        stop = endsApart ? Self.stop(route, length: length).flatMap { Self.point(at: $0, points) } : nil
        turns = route.turns
        profile = legs.flatMap(\.profile)
        climb = legs.isEmpty ? nil : legs.reduce(0) { $0 + CourseResolver.climbed($1.points) }
        totalMeters = route.legs.last?.endMeters ?? 0
        let passes = CourseMarks.passes(resolved.course.marks, on: points)
        marks = passes.filter { !CourseMarks.positions(of: $0, on: route).isEmpty }.map(\.mark)
        markPositions = CourseMarks.positions(passes, on: route)
    }

    var variation: Double {
        let altitudes = profile.map(\.altitude)
        return (altitudes.max() ?? 0) - (altitudes.min() ?? 0)
    }

    var chartProfile: [CourseProfilePoint] {
        guard profile.count > C.altitudeSamples else { return profile }
        let step = Double(profile.count - 1) / Double(C.altitudeSamples - 1)
        return (0..<C.altitudeSamples).map { profile[Int((Double($0) * step).rounded())] }
    }

    private static func stop(_ route: CourseRoute, length: Double) -> Double? {
        guard let end = route.legs.last?.to, min(end, length - end) >= C.minimumStopMeters else { return nil }
        return end
    }

    private static func usedSegments(_ segments: [CourseSegment], route: CourseRoute) -> [CourseSegment] {
        guard let index = route.legs.firstIndex(where: { $0.to >= route.reach }) else { return [] }
        let start = route.legs[index].startMeters
        return segments.filter { $0.lap == index }.map {
            CourseSegment(startMeters: $0.startMeters - start, meters: $0.meters, grade: $0.grade, kind: $0.kind, lap: 0, role: $0.role)
        }
    }

    private static func altitudeLegs(
        _ points: [GarminCoursePoint], route: CourseRoute
    ) -> [(points: [GarminCoursePoint], profile: [CourseProfilePoint])] {
        guard points.count > 1 else { return [] }
        return route.legs.map { leg in
            let forward = clipped(points, from: min(leg.from, leg.to), to: max(leg.from, leg.to))
            let ordered = leg.from > leg.to ? forward.reversed() : forward
            var profile = ordered.compactMap { point in
                point.altitude.map { CourseProfilePoint(meters: leg.startMeters + abs(point.distance - leg.from), altitude: $0) }
            }
            if let last = profile.last, last.meters < leg.endMeters {
                profile.append(CourseProfilePoint(meters: leg.endMeters, altitude: last.altitude))
            }
            return (ordered, profile)
        }
    }

    private static func clipped(_ points: [GarminCoursePoint], from start: Double, to end: Double) -> [GarminCoursePoint] {
        guard end > start, let first = point(at: start, points), let last = point(at: end, points) else { return [] }
        return [first] + points.filter { $0.distance > start && $0.distance < end } + [last]
    }

    private static func point(at meters: Double, _ points: [GarminCoursePoint]) -> GarminCoursePoint? {
        guard let index = points.firstIndex(where: { $0.distance >= meters }) else {
            return points.last.map { moved($0, to: meters) }
        }
        let next = points[index]
        guard index > 0, next.distance > meters else { return moved(next, to: meters) }
        let previous = points[index - 1]
        let fraction = (meters - previous.distance) / (next.distance - previous.distance)
        let altitude = previous.altitude.flatMap { from in next.altitude.map { from + ($0 - from) * fraction } }
        return GarminCoursePoint(
            latitude: previous.latitude + (next.latitude - previous.latitude) * fraction,
            longitude: previous.longitude + (next.longitude - previous.longitude) * fraction, altitude: altitude, distance: meters
        )
    }

    private static func moved(_ point: GarminCoursePoint, to meters: Double) -> GarminCoursePoint {
        GarminCoursePoint(latitude: point.latitude, longitude: point.longitude, altitude: point.altitude, distance: meters)
    }
}
