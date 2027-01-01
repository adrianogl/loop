import Foundation
import GarminAPI
import Insights
import Metrics

struct CourseMapPlan {
    let drawing: CourseRouteDrawing
    let track: [GarminCoursePoint]
    let legs: [CourseMapLeg]
    let scenes: [CourseMapLeg: CourseMapScene]

    init(_ resolved: ResolvedCourse, workout: TrainerWorkout) {
        let drawing = CourseRouteDrawing(resolved)
        let route = resolved.route
        let isOutside = resolved.hill?.outside != nil
        let points = CourseResolver.measured(resolved.course)
        let track = isOutside ? points : Self.track(points, route: route)
        let stages = CourseMapStages.stages(workout, hill: resolved.hill)
        let passes = isOutside ? [] : CourseMarks.passes(resolved.course.marks, on: points)
        let firstLeg = isOutside ? nil : route.legs.first { $0.to >= route.reach }

        let whole = CourseMapScene(
            range: 0...max(drawing.totalMeters, 1), points: drawing.used, segments: drawing.usedSegments, rest: isOutside ? drawing.rest : [],
            hill: drawing.hill, kilometerPath: firstLeg.map { CourseRouteDrawing.clipped(track, from: $0.startMeters, to: $0.endMeters) } ?? [],
            terrain: drawing.segments, profile: drawing.chartProfile, turns: drawing.turns, marks: drawing.marks, positions: drawing.markPositions,
            stages: stages
        )
        var scenes = [CourseMapLeg.whole: whole]
        if route.legs.map(\.role) == [.out, .back] {
            for (index, leg) in route.legs.enumerated() {
                scenes[index == 0 ? .out : .back] = Self.scene(leg, index: index, track: track, drawing: drawing, stages: stages, passes: passes, route: route)
            }
        }
        self.drawing = drawing
        self.track = track
        self.scenes = scenes
        legs = CourseMapLeg.allCases.filter { scenes[$0] != nil }
    }

    var hasAltitude: Bool { drawing.profile.count > 1 }

    var start: GarminCoursePoint? { drawing.used.first }

    var levels: [Double] {
        let altitudes = drawing.profile.map(\.altitude)
        guard let low = altitudes.min(), let high = altitudes.max() else { return [] }
        return high - low < CourseMapPageConstants.minimumLevelGap ? [high] : [low, high]
    }

    var initialMeters: Double {
        let segment = drawing.segments.first { $0.kind == .climb } ?? drawing.segments.first
        return segment.map { $0.startMeters + $0.meters / 2 } ?? 0
    }

    func scene(_ leg: CourseMapLeg) -> CourseMapScene? {
        scenes[leg] ?? scenes[.whole]
    }

    func point(at meters: Double) -> GarminCoursePoint? {
        CourseRouteDrawing.point(at: meters, track)
    }

    func reading(at meters: Double, in scene: CourseMapScene) -> CourseMapReading? {
        Self.altitude(at: meters, drawing.profile).map {
            CourseMapReading(meters: meters, segment: CourseSegments.segment(at: meters, scene.terrain), altitude: $0)
        }
    }

    func path(of stage: CourseMapStage) -> [GarminCoursePoint] {
        switch stage.place {
        case .stretch(let range): CourseRouteDrawing.clipped(track, from: range.lowerBound, to: range.upperBound)
        case .hill: drawing.hill
        case .outside: []
        }
    }

    func meters(of stage: CourseMapStage, in range: ClosedRange<Double>) -> Double? {
        switch stage.place {
        case .stretch(let stretch), .hill(let stretch?):
            (max(stretch.lowerBound, range.lowerBound) + min(stretch.upperBound, range.upperBound)) / 2
        case .hill(nil): range.upperBound
        case .outside: nil
        }
    }

    static func moved(_ meters: Double, to range: ClosedRange<Double>, turn: Double?) -> Double {
        guard !range.contains(meters) else { return meters }
        return clamped(turn.map { 2 * $0 - meters } ?? meters, to: range)
    }

    static func clamped(_ meters: Double, to range: ClosedRange<Double>) -> Double {
        min(max(meters, range.lowerBound), range.upperBound)
    }

    private static func scene(
        _ leg: CourseLeg, index: Int, track: [GarminCoursePoint], drawing: CourseRouteDrawing, stages: [CourseMapStage], passes: [CourseMarkPasses],
        route: CourseRoute
    ) -> CourseMapScene {
        let range = leg.startMeters...leg.endMeters
        let points = CourseRouteDrawing.clipped(track, from: leg.startMeters, to: leg.endMeters)
        let segments = drawing.segments.filter { $0.lap == index }
        let positions = CourseMarkPositions(
            water: drawing.markPositions.water.filter(range.contains), crossings: drawing.markPositions.crossings.filter(range.contains)
        )
        return CourseMapScene(
            range: range, points: points, segments: segments, rest: [], hill: [], kilometerPath: points, terrain: segments,
            profile: CourseRouteDrawing.sampled(profile(drawing.profile, in: range)), turns: [],
            marks: passes.filter { CourseMarks.positions(of: $0, on: route).contains(where: range.contains) }.map(\.mark), positions: positions,
            stages: stages.filter { overlaps($0, range) }
        )
    }

    private static func overlaps(_ stage: CourseMapStage, _ range: ClosedRange<Double>) -> Bool {
        guard case .stretch(let stretch) = stage.place else { return false }
        return min(stretch.upperBound, range.upperBound) - max(stretch.lowerBound, range.lowerBound) >= CourseMapPageConstants.minimumOverlapMeters
    }

    private static func track(_ points: [GarminCoursePoint], route: CourseRoute) -> [GarminCoursePoint] {
        route.legs.flatMap { leg in
            let forward = CourseRouteDrawing.clipped(points, from: min(leg.from, leg.to), to: max(leg.from, leg.to))
            return (leg.from > leg.to ? forward.reversed() : forward).map {
                GarminCoursePoint(
                    latitude: $0.latitude, longitude: $0.longitude, altitude: $0.altitude, distance: leg.startMeters + abs($0.distance - leg.from)
                )
            }
        }
    }

    private static func profile(_ profile: [CourseProfilePoint], in range: ClosedRange<Double>) -> [CourseProfilePoint] {
        guard let first = altitude(at: range.lowerBound, profile), let last = altitude(at: range.upperBound, profile) else { return [] }
        return [CourseProfilePoint(meters: range.lowerBound, altitude: first)]
            + profile.filter { $0.meters > range.lowerBound && $0.meters < range.upperBound }
            + [CourseProfilePoint(meters: range.upperBound, altitude: last)]
    }

    private static func altitude(at meters: Double, _ profile: [CourseProfilePoint]) -> Double? {
        guard let index = profile.firstIndex(where: { $0.meters >= meters }) else { return profile.last?.altitude }
        let next = profile[index]
        guard index > 0, next.meters > meters else { return next.altitude }
        let previous = profile[index - 1]
        return previous.altitude + (next.altitude - previous.altitude) * (meters - previous.meters) / (next.meters - previous.meters)
    }
}
