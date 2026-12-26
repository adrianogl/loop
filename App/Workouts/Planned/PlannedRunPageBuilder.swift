import Foundation
import GarminAPI
import Insights
import LoopCore
import WorkoutAnalysis

enum PlannedRunPageBuilder {
    private typealias C = PlannedRunPageConstants

    static func page(_ input: PlannedRunPageInput) -> PlannedRunPageData {
        let plan = input.plan
        let zones = input.zones
        let run = PlannedRunReader.read(plan, paces: zones.paces, bands: zones.bands)
        return PlannedRunPageData(
            title: title(plan, kind: run.kind, today: input.today), summary: summary(plan, run: run),
            origin: input.trainer == nil ? C.coachOrigin : C.trainerOrigin,
            difficulty: input.trainer?.difficulty ?? TrainerDifficulty.planned(plan, paces: zones.paces, bands: zones.bands, fallback: input.easyBand),
            numbers: numbers(plan, run: run, easyBand: input.easyBand),
            bars: PlannedRunStages.bars(plan, run: run, zones: zones), stages: PlannedRunStages.rows(plan, run: run, zones: zones),
            stridesNote: PlannedRunStages.stridesNote(plan),
            reason: input.trainer?.reason ?? PlannedRunReader.reason(for: run, paces: zones.paces), method: input.trainer?.method
        )
    }

    private static func title(_ plan: PlannedWorkout, kind: TrainerDayKind?, today: Day) -> String {
        TrainerDayScreenText.sentence(name(plan, kind: kind), day: Day(iso: plan.day), today: today)
    }

    private static func name(_ plan: PlannedWorkout, kind: TrainerDayKind?) -> String {
        guard let kind, kind != .race, let meters = plan.estimatedMeters, meters > 0 else { return PlanText.title(plan.title) }
        return "\(TrainerText.kindName(kind)) \(TrainerText.distance(meters))"
    }

    private static func summary(_ plan: PlannedWorkout, run: PlannedRun) -> String? {
        if run.isBlocks || run.blocks.count > 1 {
            let labels = run.blocks.compactMap(label)
            guard labels.count == run.blocks.count else { return nil }
            let shape = labels.count > C.maximumListedBlocks ? String(format: C.partsFormat, labels.count) : labels.joined(separator: C.blockSeparator)
            return [shape, run.isBlocks ? run.kind.flatMap { C.zoneCaptions[$0] } : nil].compactMap { $0 }.joined(separator: " ") + C.period
        }
        let work = plan.steps.first { ($0.kind == .active || $0.kind == .other) && $0.children.isEmpty }
        guard run.paces.isEmpty, let work, let target = PlanText.target(work) else { return nil }
        return String(format: C.continuousTargetFormat, target) + C.period
    }

    private static func label(_ block: PlannedRunBlock) -> String? {
        guard let size = block.meters.map(TrainerText.distance) ?? block.seconds.map(PlannedRunStages.duration) else { return nil }
        return block.repeats > 1 ? String(format: C.seriesFormat, block.repeats, size) : size
    }

    static func time(_ plan: PlannedWorkout, easyBand: PaceBand?) -> RunTimeRange? {
        if let range = PlannedTimeEstimate.total(plan, fallback: easyBand) { return range }
        guard let seconds = plan.estimatedSeconds, seconds > 0 else { return nil }
        let rounded = (seconds / RunTimeConstants.secondsPerMinute).rounded() * RunTimeConstants.secondsPerMinute
        return RunTimeRange(fastest: rounded, slowest: rounded, approximate: true)
    }

    private static func numbers(_ plan: PlannedWorkout, run: PlannedRun, easyBand: PaceBand?) -> [DSStatItem] {
        var items: [DSStatItem] = []
        if let meters = plan.estimatedMeters, meters > 0 { items.append(DSStatItem(value: TrainerText.distance(meters), caption: C.distance)) }
        if let range = time(plan, easyBand: easyBand) { items.append(DSStatItem(value: RunTimeText.range(range), caption: C.time)) }
        let zone = run.kind.flatMap { C.zoneCaptions[$0] } ?? C.blocks
        if run.isBlocks, let main = run.mainMeters.map(TrainerText.distance) ?? run.mainSeconds.map(PlannedRunStages.duration) {
            items.append(DSStatItem(value: main, caption: zone))
        }
        if let fastest = run.paces.map(\.fastest).min(), let slowest = run.paces.map(\.slowest).max() {
            items.append(DSStatItem(value: "\(WorkoutFormat.clock(fastest))–\(WorkoutFormat.clock(slowest))", caption: run.isBlocks ? PlannedRunPageText.paceCaption(zone) : C.pace))
        }
        return items
    }
}
