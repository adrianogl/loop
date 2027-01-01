import Foundation
import Metrics
import WorkoutAnalysis

private typealias C = TrainerEngineCourseConstants

extension TrainerEngine {
    public static func coursed(_ workout: TrainerWorkout, profile: [(distance: Double, altitude: Double)], kind: CourseKind) -> TrainerWorkout {
        guard workout.kind != .race, workout.kind != .off, !workout.steps.isEmpty, workout.totalMeters > 0,
              !workout.steps.contains(where: { $0.turnsAfter == true }) else { return workout }
        let route = CourseSegments.route(profile: profile, kind: kind, meters: workout.totalMeters)
        guard let steps = coursedSteps(workout.steps, of: workout, profile: profile, route: route, meters: workout.totalMeters, limit: C.maximumGarminSteps) else {
            return workout
        }
        var result = workout
        result.steps = steps
        return result
    }

    static func coursedSteps(
        _ steps: [TrainerStep], of workout: TrainerWorkout, profile: [(distance: Double, altitude: Double)], route: CourseRoute, meters: Double,
        limit: Int
    ) -> [TrainerStep]? {
        var minimum = CourseSegmentsConstants.minimumSegmentMeters
        while minimum <= max(meters, CourseSegmentsConstants.minimumSegmentMeters) {
            let segments = CourseSegments.segments(profile: profile, route: route, minimumMeters: minimum)
            guard !segments.isEmpty else { return nil }
            let coursed = coursedSteps(steps, of: workout, segments: segments)
            if coursed.count <= limit { return coursed }
            minimum *= C.minimumSegmentGrowthFactor
        }
        return nil
    }

    public static func courseAdjustment(_ workout: TrainerWorkout) -> CourseAdjustment? {
        var targets: [CourseTarget] = []
        var position = 0.0
        func add(_ step: TrainerStep) {
            let meters = step.kind == .recovery && (step.restSeconds ?? 0) > 0 ? 0 : step.meters
            if let course = step.course, !step.isStrides, meters > 0 {
                targets.append(CourseTarget(
                    startMeters: position, meters: meters, terrain: terrain(course.kind), grade: course.grade, lap: course.lap,
                    paceShift: course.paceShift ?? 0, leg: leg(course.role)
                ))
            }
            position += meters
        }
        let hill = hillIndex(workout).flatMap { workout.steps[$0].course == nil ? nil : $0 }
        for (index, step) in workout.steps.enumerated() {
            if index == hill {
                for _ in 0..<step.repeats {
                    add(step)
                    add(workout.steps[index + 1])
                }
                break
            }
            for _ in 0..<max(step.repeats, 1) { add(step) }
        }
        return targets.isEmpty ? nil : CourseAdjustment(targets: targets)
    }

    private static func terrain(_ kind: CourseSegmentKind) -> CourseTerrain {
        switch kind {
        case .climb: .climb
        case .flat: .flat
        case .descent: .descent
        }
    }

    private static func leg(_ role: CourseLegRole?) -> CourseTargetLeg? {
        switch role {
        case .out: .out
        case .back: .back
        case .lap, nil: nil
        }
    }

    static func coursedSteps(_ steps: [TrainerStep], of workout: TrainerWorkout, segments: [CourseSegment]) -> [TrainerStep] {
        var result: [TrainerStep] = []
        var position = 0.0
        for unit in courseUnits(steps) {
            let meters = unit.reduce(0.0) { $0 + $1.meters * Double(max($1.repeats, 1)) }
            if unit.count == 1, let step = unit.first, step.paceLow != nil, step.paceHigh != nil, !step.isStrides, step.meters >= C.uncutStepMeters {
                result += cut(step, at: position, segments: segments, maximumSlowdown: maximumSlowdown(step, in: workout))
            } else {
                result += unit.map {
                    averaged($0, from: position, meters: meters, segments: segments, maximumSlowdown: maximumSlowdown($0, in: workout))
                }
            }
            position += meters
        }
        return result
    }

    private static func courseUnits(_ steps: [TrainerStep]) -> [[TrainerStep]] {
        var units: [[TrainerStep]] = []
        var pending: [TrainerStep] = []
        var index = 0
        func flush() {
            units += expandedSteps(pending).map { [$0] }
            pending = []
        }
        while index < steps.count {
            let step = steps[index]
            guard step.isStrides, step.repeats > 0 else {
                pending.append(step)
                index += 1
                continue
            }
            flush()
            if step.kind == .work, index + 1 < steps.count, steps[index + 1].isStrides, steps[index + 1].kind == .recovery {
                units.append([step, steps[index + 1]].filter { $0.repeats > 0 })
                index += 2
            } else {
                units.append([step])
                index += 1
            }
        }
        flush()
        return units
    }

    private static func cut(_ step: TrainerStep, at start: Double, segments: [CourseSegment], maximumSlowdown: Double) -> [TrainerStep] {
        let end = start + step.meters
        var bounds = segments.map(\.startMeters).filter { $0 > start && $0 < end }
        bounds = [start] + bounds + [end]
        var pieces = zip(bounds, bounds.dropFirst()).map { (start: $0, meters: $1 - $0) }
        while pieces.count > 1, let short = pieces.indices.first(where: { pieces[$0].meters < C.minimumPieceMeters - C.positionToleranceMeters }) {
            let other = short == 0 ? 1 : short - 1
            let lower = min(short, other)
            pieces.replaceSubrange(lower...lower + 1, with: [(start: pieces[lower].start, meters: pieces[lower].meters + pieces[lower + 1].meters)])
        }
        let last = pieces.count - 1
        return pieces.enumerated().map { index, piece in
            var result = averaged(step, from: piece.start, meters: piece.meters, segments: segments, maximumSlowdown: maximumSlowdown)
            result.meters = piece.meters
            result.turnsAfter = index == last ? step.turnsAfter : nil
            return result
        }
    }

    static func maximumSlowdown(_ step: TrainerStep, in workout: TrainerWorkout) -> Double {
        let zone = step.kind == .recovery ? TrainerZonesConstants.easy : TrainerZones.zone(step, in: workout)
        guard let zone, zone <= TrainerZonesConstants.easy else { return CourseSegmentsConstants.maximumSlowdown }
        return CourseSegmentsConstants.easyMaximumSlowdown
    }

    private static func averaged(
        _ step: TrainerStep, from start: Double, meters: Double, segments: [CourseSegment], maximumSlowdown: Double
    ) -> TrainerStep {
        var result = step
        result.course = courseInfo(from: start, meters: meters, segments: segments)
        guard let low = step.paceLow, let high = step.paceHigh else { return result }
        let shift = CourseSegments.paceShift(
            center: (low + high) / 2, from: start, meters: meters, segments: segments, maximumSlowdown: maximumSlowdown
        )
        result.paceLow = low + shift
        result.paceHigh = high + shift
        result.course?.paceShift = shift
        return result
    }

    private static func courseInfo(from start: Double, meters: Double, segments: [CourseSegment]) -> TrainerStepCourse? {
        let end = start + meters
        let overlaps = segments.map { segment in (segment, min(end, segment.endMeters) - max(start, segment.startMeters)) }.filter { $0.1 > 0 }
        guard meters > 0, let dominant = overlaps.max(by: { $0.1 < $1.1 })?.0 else {
            return CourseSegments.segment(at: start, segments).map { TrainerStepCourse(kind: $0.kind, grade: $0.grade, lap: $0.lap, role: $0.role) }
        }
        let grade = overlaps.reduce(0.0) { $0 + $1.0.grade * $1.1 } / overlaps.reduce(0.0) { $0 + $1.1 }
        let spansLegs = overlaps.contains { $0.0.lap != dominant.lap }
        return TrainerStepCourse(
            kind: spansLegs ? CourseSegments.kindOf(grade) : dominant.kind, grade: grade, lap: dominant.lap, role: dominant.role
        )
    }
}
