import Foundation
import GarminAPI
import Insights
import WorkoutAnalysis

enum TodayWorkoutLineText {
    private typealias C = TodayConstants

    static func lines(_ steps: [PlannedStep], zones: PlanZones?, workout: String? = nil) -> [TodayWorkoutLine] {
        var lines: [TodayWorkoutLine] = []
        func append(_ step: PlannedStep, title: String) {
            lines.append(TodayWorkoutLine(id: lines.count, title: title, details: details(step, zones: zones)))
        }
        func appendRest(_ step: PlannedStep) {
            guard !lines.isEmpty, let amount = amount(step) else { return append(step, title: name(step)) }
            lines[lines.count - 1].details.append(String(format: C.workoutRestFormat, amount))
        }
        for step in steps {
            if step.isStrides {
                append(step.children.first ?? step, title: PlanText.stridesTitle(step, workout: workout))
            } else if step.children.isEmpty {
                isRest(step) ? appendRest(step) : append(step, title: name(step))
            } else {
                for child in step.children {
                    if isRest(child), child != step.children.first {
                        appendRest(child)
                    } else {
                        append(child, title: String(format: C.workoutRepeatFormat, step.repeats, amount(child) ?? name(child)))
                    }
                }
            }
        }
        return lines
    }

    static func summary(_ steps: [PlannedStep], zones: PlanZones?, workout: String? = nil) -> String {
        guard let main = mainStep(steps, zones: zones), let line = lines([main], zones: zones, workout: workout).first else { return "" }
        return ([line.title] + line.details).joined(separator: C.planDetailSeparator)
    }

    private static func mainStep(_ steps: [PlannedStep], zones: PlanZones?) -> PlannedStep? {
        let work = steps.filter { !$0.isStrides && !isRest($0) }
        return (work.isEmpty ? steps : work).max { rank($0, zones: zones) < rank($1, zones: zones) }
    }

    private static func rank(_ step: PlannedStep, zones: PlanZones?) -> (Int, Double) {
        let flat = step.flattened
        return (flat.map { PlanText.level($0, zones: zones) }.max() ?? 0, flat.map(PlanText.weight).reduce(0, +))
    }

    private static func details(_ step: PlannedStep, zones: PlanZones?) -> [String] {
        let target = PlanText.target(step).map(bare)
        let zone = zones?.zone(step).map { String(format: C.planZoneFormat, $0) }
        return [target, zone == target ? nil : zone].compactMap { $0 }
    }

    private static func name(_ step: PlannedStep) -> String {
        [C.planStepNames[step.kind], amount(step)].compactMap { $0 }.joined(separator: " ")
    }

    private static func amount(_ step: PlannedStep) -> String? {
        if let meters = step.meters { return PlanText.distance(meters) }
        return step.seconds.map { rest(TrainerText.restClock($0)) }
    }

    private static func isRest(_ step: PlannedStep) -> Bool {
        step.kind == .rest || step.kind == .recovery
    }

    private static func bare(_ pace: String) -> String {
        pace.replacingOccurrences(of: WorkoutConstants.paceUnit, with: "")
    }

    private static func rest(_ clock: String) -> String {
        guard clock.hasSuffix(C.workoutFullMinuteSuffix) else { return clock }
        return clock.dropLast(C.workoutFullMinuteSuffix.count) + C.workoutMinuteSuffix
    }
}
