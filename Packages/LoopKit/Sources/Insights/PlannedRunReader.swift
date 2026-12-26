import Foundation
import GarminAPI
import LoopCore

private typealias C = PlannedRunConstants
private typealias Z = TrainerZonesConstants

public enum PlannedRunReader {
    public static func read(_ plan: PlannedWorkout, paces: TrainerPaces?, bands: [TrainerZoneBand]) -> PlannedRun {
        let groups = plan.steps.filter { isRepeatedWork($0) }
        let main = groups.isEmpty ? plan.steps.filter { !$0.isAccelerations && $0.children.isEmpty && isWork($0) } : groups
        let works = main.flatMap(\.flattened).filter(isWork)
        let pauses = groups.isEmpty ? innerPauses(plan.steps) : groups.flatMap(\.flattened).filter(isPause)
        let zones = works.map { $0.target == nil ? nil : TrainerZones.zone(planned: $0, paces: paces, bands: bands) }
        var run = PlannedRun(
            kind: nil, blocks: blocks(main), pause: pause(pauses), hasStrides: plan.steps.contains(where: \.isAccelerations),
            paces: works.compactMap(pace), hasHeartRateTarget: works.contains { isHeartRate($0.target) }
        )
        run.kind = kind(plan, run: run, zones: zones)
        return run
    }

    private static func kind(_ plan: PlannedWorkout, run: PlannedRun, zones: [Int?]) -> TrainerDayKind? {
        let name = plan.title.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
        func mentions(_ words: [String]) -> Bool { words.contains(where: name.contains) }
        if mentions(ExternalDayKind.raceWords), !mentions(C.notRaceWords), !run.isBlocks { return .race }
        if mentions(C.vo2Words) { return .vo2max }
        if mentions(C.thresholdWords) { return .threshold }
        if mentions(ExternalDayKind.longWords) { return .long }
        if !run.isBlocks, mentions(C.easyWords) { return .easy }
        let known = Set(zones)
        if known == [Z.fast] { return .vo2max }
        if known == [Z.threshold] { return .threshold }
        guard !run.isBlocks else { return nil }
        if (plan.estimatedMeters ?? 0) >= C.longMeters || (plan.estimatedSeconds ?? 0) >= C.longSeconds { return .long }
        return !zones.isEmpty && zones.allSatisfy { $0.map { $0 <= Z.easy } ?? false } ? .easy : nil
    }

    private static func blocks(_ steps: [PlannedStep]) -> [PlannedRunBlock] {
        steps.flatMap { step in
            step.children.isEmpty
                ? [PlannedRunBlock(repeats: 1, meters: step.meters, seconds: step.seconds)]
                : step.children.flatMap(\.flattened).filter(isWork).map { PlannedRunBlock(repeats: step.repeats, meters: $0.meters, seconds: $0.seconds) }
        }
        .reduce(into: []) { result, block in
            if let last = result.last, last.meters == block.meters, last.seconds == block.seconds {
                result[result.count - 1].repeats += block.repeats
            } else {
                result.append(block)
            }
        }
    }

    private static func innerPauses(_ steps: [PlannedStep]) -> [PlannedStep] {
        guard let first = steps.firstIndex(where: isMainLeaf), let last = steps.lastIndex(where: isMainLeaf), first < last else { return [] }
        return steps[first...last].filter { $0.children.isEmpty && isPause($0) }
    }

    private static func isMainLeaf(_ step: PlannedStep) -> Bool { step.children.isEmpty && isWork(step) }

    private static func isRepeatedWork(_ step: PlannedStep) -> Bool {
        step.repeats > 1 && !step.isAccelerations && step.children.contains { $0.flattened.contains(where: isWork) }
    }

    private static func isWork(_ step: PlannedStep) -> Bool { step.kind == .active || step.kind == .other }

    private static func isPause(_ step: PlannedStep) -> Bool { step.kind == .rest || step.kind == .recovery }

    private static func pause(_ steps: [PlannedStep]) -> PlannedRunPause? {
        guard !steps.isEmpty else { return nil }
        return steps.allSatisfy { $0.kind == .rest } ? .standing : .moving
    }

    private static func pace(_ step: PlannedStep) -> PaceBand? {
        guard case .pace(let fastest, let slowest) = step.target else { return nil }
        return PaceBand(fastest: fastest, slowest: slowest)
    }

    private static func isHeartRate(_ target: PlannedTarget?) -> Bool {
        switch target {
        case .heartRate, .zone: true
        case .pace, nil: false
        }
    }
}
