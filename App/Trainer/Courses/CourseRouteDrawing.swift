import Foundation
import GarminAPI
import Metrics

extension CourseRouteDrawing {
    private typealias C = CourseConstants

    init(_ resolved: ResolvedCourse) {
        if let plan = resolved.hill, plan.outside != nil {
            self.init(outside: plan.hill, course: resolved.course)
        } else {
            self.init(onCourse: resolved)
        }
    }

    private init(onCourse resolved: ResolvedCourse) {
        let points = CourseResolver.measured(resolved.course)
        let route = resolved.route
        let length = points.last?.distance ?? 0
        let hill = resolved.hill?.hill
        let reach = max(route.reach, hill?.footMeters ?? 0, hill?.topMeters ?? 0)
        let coversCourse = reach >= length - C.reachSlackMeters
        let segments = CourseSegments.segments(profile: CourseResolver.profile(resolved.course), route: route)
        let legs = Self.altitudeLegs(points.filter { $0.altitude != nil }, route: route)

        used = coversCourse ? points : Self.clipped(points, from: 0, to: reach)
        rest = coversCourse ? [] : Self.clipped(points, from: reach, to: length)
        self.segments = segments
        usedSegments = hill == nil ? Self.usedSegments(segments, route: route) : CourseResolver.segments(resolved.course)
        self.hill = hill.map { Self.clipped(points, from: min($0.footMeters, $0.topMeters), to: max($0.footMeters, $0.topMeters)) } ?? []
        let endsApart = resolved.course.kind == .pointToPoint && hill == nil && route.legs.count == 1
        turn = hill != nil ? Self.hillTurn(route).flatMap { Self.point(at: $0, points) } : endsApart ? nil : route.legs.first { $0.role == .out && ($0.startMeters == 0 || $0.to >= C.minimumMarkedTurnMeters) }.flatMap { Self.point(at: $0.to, points) }
        finish = endsApart && !route.legs.isEmpty ? points.last : nil
        stop = hill.map { $0.footMeters }.flatMap { Self.point(at: $0, points) } ?? (endsApart ? Self.stop(route, length: length).flatMap { Self.point(at: $0, points) } : nil)
        turns = route.turns
        profile = legs.flatMap(\.profile)
        climb = legs.isEmpty ? nil : legs.reduce(0) { $0 + CourseResolver.climbed($1.points) }
        totalMeters = route.legs.last?.endMeters ?? 0
        let passes = CourseMarks.passes(resolved.course.marks, on: points)
        marks = passes.filter { !CourseMarks.positions(of: $0, on: route).isEmpty }.map(\.mark)
        markPositions = CourseMarks.positions(passes, on: route)
    }

    private init(outside hill: CourseHill, course: SavedCourse) {
        let points = CourseResolver.measured(course)
        let length = points.last?.distance ?? 0
        let forward = Self.clipped(points, from: min(hill.footMeters, hill.topMeters), to: max(hill.footMeters, hill.topMeters))
        let climbed = hill.footMeters > hill.topMeters ? Array(forward.reversed()) : forward
        let known = points.filter { $0.altitude != nil }
        used = climbed
        rest = points
        usedSegments = []
        segments = CourseResolver.segments(course)
        turn = nil
        finish = nil
        stop = nil
        turns = []
        profile = known.compactMap { point in point.altitude.map { CourseProfilePoint(meters: point.distance, altitude: $0) } }
        climb = known.count > 1 ? CourseResolver.climbed(known) : nil
        self.hill = climbed
        totalMeters = length
        marks = []
        markPositions = CourseMarkPositions()
        showsDirection = false
        framesRest = length <= C.outsideWholeCourseMeters
    }

    var variation: Double {
        let altitudes = profile.map(\.altitude)
        return (altitudes.max() ?? 0) - (altitudes.min() ?? 0)
    }

    var chartProfile: [CourseProfilePoint] {
        Self.sampled(profile)
    }

    static func sampled(_ profile: [CourseProfilePoint]) -> [CourseProfilePoint] {
        guard profile.count > C.altitudeSamples else { return profile }
        let step = Double(profile.count - 1) / Double(C.altitudeSamples - 1)
        return (0..<C.altitudeSamples).map { profile[Int((Double($0) * step).rounded())] }
    }

    private static func hillTurn(_ route: CourseRoute) -> Double? {
        Array(zip(route.legs, route.legs.dropFirst())).last { $0.0.role == .out && $0.1.role == .back }?.0.to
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

    static func clipped(_ points: [GarminCoursePoint], from start: Double, to end: Double) -> [GarminCoursePoint] {
        guard end > start, let first = point(at: start, points), let last = point(at: end, points) else { return [] }
        return [first] + points.filter { $0.distance > start && $0.distance < end } + [last]
    }

    static func point(at meters: Double, _ points: [GarminCoursePoint]) -> GarminCoursePoint? {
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
