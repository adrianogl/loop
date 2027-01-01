import Foundation
import Metrics

private typealias C = TrainerEngineCourseConstants

extension TrainerEngine {
    public static func fastStretches(of workout: TrainerWorkout) -> [CourseStretchRange] {
        guard prefersFlat(workout) else { return [] }
        var stretches: [CourseStretchRange] = []
        var position = 0.0
        for step in expandedSteps(workout.steps) {
            let meters = movingMeters(step)
            if step.kind == .work, meters > 0 {
                if let last = stretches.last, abs(last.endMeters - position) < C.positionToleranceMeters {
                    stretches[stretches.count - 1] = CourseStretchRange(startMeters: last.startMeters, meters: last.meters + meters)
                } else {
                    stretches.append(CourseStretchRange(startMeters: position, meters: meters))
                }
            }
            position += meters
        }
        return stretches
    }

    public static func hillNeed(of workout: TrainerWorkout) -> CourseHillNeed? {
        guard let index = hillIndex(workout) else { return nil }
        let climb = workout.steps[index]
        return CourseHillNeed(hillMeters: climb.meters, approachMeters: approachMeters(workout, hillIndex: index), repeats: climb.repeats)
    }

    public static func coursed(
        _ workout: TrainerWorkout, profile: [(distance: Double, altitude: Double)], kind: CourseKind, hill: CourseHill
    ) -> TrainerWorkout {
        guard let index = hillIndex(workout), abs(workout.steps[index].meters - hill.meters) < C.hillToleranceMeters else {
            return coursed(workout, profile: profile, kind: kind)
        }
        let approach = Array(workout.steps[..<index])
        let meters = approachMeters(workout, hillIndex: index)
        var coursedApproach = approach
        var lap = 0
        if !hill.approachOutside {
            let distances = profile.map(\.distance)
            guard let first = distances.min(), let last = distances.max(),
                  let route = CourseRoute.toHill(kind: kind, courseMeters: last - first, approachMeters: meters, footMeters: hill.footMeters)
            else { return coursed(workout, profile: profile, kind: kind) }
            coursedApproach = coursedSteps(approach, of: workout, profile: profile, route: route, meters: meters, limit: C.maximumGarminSteps - 2) ?? approach
            lap = route.legs.count
        }
        var climb = workout.steps[index]
        var descent = workout.steps[index + 1]
        climb.course = TrainerStepCourse(kind: .climb, grade: hill.grade, lap: lap)
        descent.course = TrainerStepCourse(kind: .descent, grade: -hill.grade, lap: lap)
        var result = workout
        result.steps = coursedApproach + [climb, descent]
        return result
    }

    static func hillIndex(_ workout: TrainerWorkout) -> Int? {
        let steps = workout.steps
        guard workout.variant == .hills || workout.variant == .hillSprints, !steps.contains(where: { $0.turnsAfter == true }),
              let index = steps.lastIndex(where: { $0.kind == .work && $0.method != .repetition && !$0.isStrides }),
              index + 2 == steps.count else { return nil }
        let climb = steps[index]
        let descent = steps[index + 1]
        guard climb.meters > 0, climb.repeats > 0, descent.kind == .recovery, descent.restSeconds == nil,
              abs(descent.meters - climb.meters) < C.hillToleranceMeters else { return nil }
        return index
    }

    private static func prefersFlat(_ workout: TrainerWorkout) -> Bool {
        switch workout.kind {
        case .threshold: true
        case .vo2max: workout.variant != .hills
        case .easy: workout.variant == .strides
        case .long, .optionalEasy, .race, .off: false
        }
    }

    private static func approachMeters(_ workout: TrainerWorkout, hillIndex: Int) -> Double {
        expandedSteps(Array(workout.steps[..<hillIndex])).reduce(0.0) { $0 + movingMeters($1) }
    }

    private static func movingMeters(_ step: TrainerStep) -> Double {
        step.kind == .recovery && (step.restSeconds ?? 0) > 0 ? 0 : step.meters
    }
}
