import Foundation
import Insights
import Metrics

enum CourseMapStages {
    private typealias C = TrainerStageConstants

    static func stages(_ workout: TrainerWorkout, hill: CourseHillPlan?) -> [CourseMapStage] {
        let steps = workout.steps
        let hillIndex = hill != nil && TrainerEngine.hillNeed(of: workout) != nil ? steps.count - 2 : nil
        var stages: [CourseMapStage] = []
        var position = 0.0
        var index = 0
        while index < steps.count {
            let step = steps[index]
            let next = index + 1 < steps.count ? steps[index + 1] : nil
            let pause = next.flatMap { isPause($0, of: step, onHill: index == hillIndex) ? $0 : nil }
            let meters = covered(step) + (pause.map(covered) ?? 0)
            let place = place(from: position, meters: meters, hill: hill, onHill: index == hillIndex)
            stages.append(CourseMapStage(
                id: stages.count, kind: step.kind, terrain: step.course?.kind, title: title(step, in: workout, place: place),
                detail: detail(step, pause: pause, in: workout, place: place), pace: pace(step), place: place
            ))
            position += meters
            index += pause == nil ? 1 : 2
        }
        return stages
    }

    private static func isPause(_ next: TrainerStep, of step: TrainerStep, onHill: Bool) -> Bool {
        guard next.kind == .recovery, step.kind != .recovery else { return false }
        return onHill || step.repeats > 1 || step.isStrides || isStopped(next)
    }

    private static func isStopped(_ step: TrainerStep) -> Bool {
        step.kind == .recovery && (step.restSeconds ?? 0) > 0
    }

    private static func covered(_ step: TrainerStep) -> Double {
        isStopped(step) ? 0 : step.meters * Double(max(step.repeats, 0))
    }

    private static func place(from start: Double, meters: Double, hill: CourseHillPlan?, onHill: Bool) -> CourseMapPlace {
        if onHill, let hill {
            let stretch = min(hill.hill.footMeters, hill.hill.topMeters)...max(hill.hill.footMeters, hill.hill.topMeters)
            return .hill(hill.outside == nil ? nil : stretch)
        }
        return hill?.outside != nil || meters <= 0 ? .outside : .stretch(start...(start + meters))
    }

    private static func title(_ step: TrainerStep, in workout: TrainerWorkout, place: CourseMapPlace) -> String {
        if step.isStrides { return String(format: TodayConstants.stridesTitleFormat, step.repeats, TrainerText.distance(step.meters)) }
        if step.kind == .steady, let course = step.course {
            return CourseMapText.terrain(course.kind) + C.listSeparator + CourseText.kilometers(step.meters)
        }
        let name = TrainerText.stepTitle(step, in: workout)
        guard step.meters > 0 else { return name }
        let isCut = step.course != nil && step.kind != .work && step.kind != .recovery
        return name + C.listSeparator + (isCut ? CourseText.kilometers(step.meters) : TrainerText.distance(step.meters))
    }

    private static func detail(_ step: TrainerStep, pause: TrainerStep?, in workout: TrainerWorkout, place: CourseMapPlace) -> String {
        let isNamedByTerrain = step.kind == .steady && !step.isStrides
        var parts: [String?] = []
        switch place {
        case .stretch(let range):
            if let course = step.course, !isNamedByTerrain { parts.append(CourseMapText.terrain(course.kind, grade: course.grade)) }
            parts.append(CourseMapText.stretch(range))
            if let course = step.course, isNamedByTerrain, course.kind != .flat { parts.append(CourseMapText.percent(course.grade)) }
            if let course = step.course, step.repeats <= 1 { parts.append(CourseMapText.gain(course, meters: step.meters)) }
        case .hill:
            if let course = step.course { parts += [CourseMapText.percent(course.grade), CourseMapText.gain(course, meters: step.meters)] }
        case .outside:
            if step.meters > 0 { parts.append(CourseHillText.outsideStep) }
            if isStopped(step) { parts.append(step.restSeconds.map(TrainerText.restClock)) }
        }
        parts.append(pause.flatMap { rest($0, after: step, in: workout, place: place) })
        return parts.compactMap { $0 }.joined(separator: CourseText.separator)
    }

    private static func rest(_ pause: TrainerStep, after step: TrainerStep, in workout: TrainerWorkout, place: CourseMapPlace) -> String? {
        if step.isStrides { return PlanText.stridesPause(pause.restSeconds) }
        if case .hill = place {
            return String(format: workout.variant == .hillSprints ? C.hillWalkFormat : C.hillJogFormat, TrainerText.distance(pause.meters))
        }
        guard isStopped(pause), let seconds = pause.restSeconds else {
            return pause.meters > 0 ? String(format: C.jogBetweenFormat, TrainerText.distance(pause.meters)) : nil
        }
        return String(format: step.repeats > 1 ? C.restBetweenFormat : CourseMapText.pauseFormat, TrainerText.restClock(seconds))
    }

    private static func pace(_ step: TrainerStep) -> String? {
        let pace = CourseStructure.pace(step)
        return pace.isEmpty ? nil : pace
    }
}
