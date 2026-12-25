import Foundation
import GarminAPI
import Insights
import WorkoutAnalysis

enum TodayWorkoutLineText {
    private typealias C = TodayConstants

    static func value(_ line: TodayWorkoutLine) -> String {
        line.details.joined(separator: C.planDetailSeparator)
    }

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

    static func lines(_ workout: TrainerWorkout) -> [TodayWorkoutLine] {
        var lines: [TodayWorkoutLine] = []
        var series: String?
        for row in TrainerText.stepRows(workout) {
            if row.isHeader {
                series = row.title.replacingOccurrences(of: C.workoutSeriesMark, with: "")
                continue
            }
            let parts = row.detail.components(separatedBy: C.planDetailSeparator).filter { !$0.isEmpty }
            if row.kind == .recovery, !lines.isEmpty {
                lines[lines.count - 1].details.append(String(format: C.workoutRestFormat, rest(parts.first ?? "")))
                continue
            }
            let size = parts.first.flatMap { $0.contains(WorkoutConstants.paceUnit) ? nil : $0 }
            let pace = parts.dropFirst(size == nil ? 0 : 1).map(bare)
            let title: String = if row.isNested, let series, let size {
                String(format: C.workoutSeriesFormat, series, size)
            } else {
                [row.title, size].compactMap { $0 }.joined(separator: " ")
            }
            let zone = row.zone.map { String(format: C.planZoneFormat, $0) }
            lines.append(TodayWorkoutLine(id: lines.count, title: title, details: pace + [zone].compactMap { $0 }))
        }
        return lines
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
