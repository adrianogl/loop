import Foundation
import Insights

enum TodayWorkoutSummaryText {
    private typealias C = TodayWorkoutSummaryConstants

    static func summary(_ workout: TrainerWorkout) -> String {
        easyWithWork(workout) ?? withoutSingleBlock(TrainerText.dayLine(workout).detail)
    }

    private static func easyWithWork(_ workout: TrainerWorkout) -> String? {
        guard [.easy, .optionalEasy, .long].contains(workout.kind), let first = workout.steps.first, first.kind != .work,
              workout.steps.filter({ $0.kind == .work }).count == 1, let work = workout.steps.first(where: { $0.kind == .work }) else { return nil }
        return [part(TrainerText.distance(first.meters), step: first), workPart(work, in: workout)].joined(separator: C.partSeparator)
    }

    private static func workPart(_ step: TrainerStep, in workout: TrainerWorkout) -> String {
        let size = TrainerText.distance(step.meters)
        let blocks = step.repeats > 1 ? String(format: TodayConstants.workoutRepeatFormat, step.repeats, size) : size
        if step.isStrides { return String(format: C.stridesFormat, blocks) }
        if workout.variant == .hillSprints { return String(format: C.hillsFormat, blocks) }
        return part(blocks, step: step)
    }

    private static func part(_ size: String, step: TrainerStep) -> String {
        guard let pace = TrainerText.paceRange(low: step.paceLow, high: step.paceHigh) else { return size }
        return String(format: C.paceFormat, size, pace.replacingOccurrences(of: WorkoutConstants.paceUnit, with: ""))
    }

    private static func withoutSingleBlock(_ text: String) -> String {
        text.hasPrefix(C.singleBlockPrefix) ? String(text.dropFirst(C.singleBlockPrefix.count)) : text
    }
}
