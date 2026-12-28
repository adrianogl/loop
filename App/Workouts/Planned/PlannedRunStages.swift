import Foundation
import GarminAPI
import Insights
import LoopCore

enum PlannedRunStages {
    private typealias C = PlannedRunPageConstants

    static func rows(_ plan: PlannedWorkout, run: PlannedRun, zones: PlanZones, workName: String? = nil) -> [TrainerStageRow] {
        var rows: [TrainerStepRow] = []
        var heartRates: [Int: String] = [:]
        func append(_ step: PlannedStep, isNested: Bool = false) {
            if case .heartRate(let low, let high) = step.target { heartRates[rows.count] = String(format: C.heartRateFormat, Int(low.rounded()), Int(high.rounded())) }
            rows.append(row(step, run: run, zones: zones, id: rows.count, isNested: isNested, workName: workName))
        }
        for step in plan.steps {
            if step.isAccelerations {
                rows.append(strides(step, workout: plan.title, zones: zones, id: rows.count))
            } else if step.children.isEmpty {
                append(step)
            } else {
                let isSeries = step.repeats > 1
                if isSeries {
                    rows.append(TrainerStepRow(id: rows.count, kind: .work, title: TrainerText.seriesTitle(step.repeats), detail: "", isHeader: true))
                }
                for child in step.children.flatMap(\.flattened) where !(isPause(child) && isOpen(child)) { append(child, isNested: isSeries) }
            }
        }
        return TrainerStageText.rows(rows, bands: zones.bands).map { stage in
            var stage = stage
            if let heartRate = heartRates[stage.id] { stage.valueDetail = heartRate }
            return stage
        }
    }

    static func bars(_ plan: PlannedWorkout, run: PlannedRun, zones: PlanZones) -> [TrainerShapeBar] {
        plan.steps.flatMap { step -> [(step: PlannedStep, isAcceleration: Bool)] in
            var flat = step.flattened
            if step.repeats > 1, !step.isAccelerations { while let last = flat.last, isPause(last) { flat.removeLast() } }
            return flat.map { ($0, step.isAccelerations) }
        }
        .enumerated().map { index, item in
            TrainerShapeBar(
                id: index, kind: item.isAcceleration && !isPause(item.step) ? .work : kind(item.step, run: run), meters: meters(item.step),
                isRest: isPause(item.step) && item.step.meters == nil, zone: zone(item.step, zones: zones)
            )
        }
    }

    static func stridesNote(_ plan: PlannedWorkout) -> String? {
        guard let index = plan.steps.firstIndex(where: \.isAccelerations) else { return nil }
        if TrainerHillsText.isHillRun(plan.title) { return TrainerHillsText.note }
        return index == plan.steps.count - 1 ? TodayConstants.stridesClosingNote : TodayConstants.stridesNote
    }

    static func duration(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        let minutes = total / C.secondsPerMinute
        let rest = total % C.secondsPerMinute
        if minutes == 0 { return String(format: C.secondsFormat, rest) }
        return rest == 0 ? String(format: C.minutesFormat, minutes) : String(format: C.minutesAndSecondsFormat, minutes, rest)
    }

    private static func row(_ step: PlannedStep, run: PlannedRun, zones: PlanZones, id: Int, isNested: Bool, workName: String?) -> TrainerStepRow {
        if isPause(step), step.meters == nil {
            return TrainerStepRow(
                id: id, kind: .recovery, title: step.kind == .rest ? TrainerText.restStepTitle : TrainerText.movingPauseTitle,
                detail: step.seconds.map(TrainerText.restClock) ?? "", isNested: isNested
            )
        }
        let size = step.meters.map(TrainerText.distance) ?? step.seconds.map(duration)
        var pace: String?
        if case .pace(let fastest, let slowest) = step.target { pace = TrainerText.paceRange(low: fastest, high: slowest) }
        let time = PlannedTimeEstimate.single(step)
        return TrainerStepRow(
            id: id, kind: kind(step, run: run), title: title(step, run: run, workName: workName), detail: [size, pace].compactMap { $0 }.joined(separator: C.detailSeparator),
            isNested: isNested, zone: zone(step, zones: zones), subtitle: time.map { RunTimeText.duration($0, repeated: isNested) }, time: time
        )
    }

    private static func strides(_ step: PlannedStep, workout: String, zones: PlanZones, id: Int) -> TrainerStepRow {
        let work = step.children.first { !isPause($0) }
        var pace: String?
        if case .pace(let fastest, let slowest)? = work?.target { pace = TrainerText.paceRange(low: fastest, high: slowest) }
        return TrainerStepRow(
            id: id, kind: .work, title: PlanText.stridesTitle(step, workout: workout), detail: pace ?? "", zone: work.flatMap { zone($0, zones: zones) },
            subtitle: TrainerHillsText.isHillRun(workout) ? TrainerHillsText.looseEffort : PlanText.stridesPause(step.children.last?.seconds)
        )
    }

    private static func title(_ step: PlannedStep, run: PlannedRun, workName: String?) -> String {
        switch step.kind {
        case .warmup: C.warmupName
        case .cooldown: C.cooldownName
        case .recovery, .rest: C.recoveryName
        case .active, .other:
            if run.isBlocks { workName ?? run.kind.flatMap { C.workNames[$0] } ?? C.blockName } else { run.blocks.count > 1 ? C.partName : C.steadyName }
        }
    }

    private static func kind(_ step: PlannedStep, run: PlannedRun) -> TrainerStepKind {
        switch step.kind {
        case .warmup: .warmup
        case .cooldown: .cooldown
        case .recovery, .rest: .recovery
        case .active, .other: run.isBlocks ? .work : .steady
        }
    }

    private static func zone(_ step: PlannedStep, zones: PlanZones) -> Int? {
        step.target == nil ? nil : zones.zone(step)
    }

    private static func meters(_ step: PlannedStep) -> Double {
        if let meters = step.meters { return meters }
        var pace = TodayConstants.planShapeDefaultPace
        if case .pace(let fastest, let slowest) = step.target { pace = (fastest + slowest) / 2 }
        return (step.seconds ?? C.openStepSeconds) / pace * WorkoutConstants.metersPerKilometer
    }

    private static func isPause(_ step: PlannedStep) -> Bool { step.kind == .rest || step.kind == .recovery }

    private static func isOpen(_ step: PlannedStep) -> Bool { step.meters == nil && step.seconds == nil }
}
