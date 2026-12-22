import Foundation
import Narrative
import WorkoutAnalysis

private typealias C = DetailedCoachConstants
private typealias T = DetailedCoachText

public enum DetailedCoach {
    public static let instructions = C.instructions

    public static func facts(for analysis: DetailedAnalysis) -> [String] {
        workoutFacts(analysis)
    }

    public static func generate(_ facts: [String]) async -> String? {
        await CoachFeedback.rewrite(facts: facts, instructions: C.instructions, limits: C.limits)
    }

    public static func generate(_ facts: [String], generator: any FeedbackGenerator) async -> String? {
        await CoachFeedback.rewrite(facts: facts, instructions: C.instructions, limits: C.limits, generator: generator)
    }

    private static func completionFact(_ analysis: DetailedAnalysis) -> String? {
        analysis.plannedMeters.map { planned in
            String(format: T.completion, DetailedFormat.kilometers(analysis.current.kilometers), DetailedFormat.kilometers(planned / 1_000))
        }
    }

    private static func workoutFacts(_ analysis: DetailedAnalysis) -> [String] {
        if let work = analysis.work { return blockFacts(analysis, work: work) }
        var facts = [completionFact(analysis)].compactMap { $0 }
        let paces = analysis.splits.map(\.paceSeconds)
        if let mean = average(paces) {
            facts.append(String(format: T.paceAverage, DetailedFormat.pace(mean), paces.count))
        }
        if let fade = analysis.fadeKm, fade > 1, let low = paces.prefix(fade - 1).min(), let high = paces.prefix(fade - 1).max(),
           let after = average(Array(paces.dropFirst(fade - 1))) {
            let lowText = DetailedFormat.pace(low)
            let highText = DetailedFormat.pace(high)
            facts.append(lowText == highText ? String(format: T.stableSingle, fade - 1, lowText) : String(format: T.stableRange, fade - 1, lowText, highText))
            facts.append(String(format: T.afterFade, fade, DetailedFormat.pace(after)))
        }
        let heartRates = analysis.splits.compactMap(\.heartRate)
        if let first = heartRates.first, let last = heartRates.last, heartRates.count > 1 {
            facts.append(String(format: T.heartRateRange, DetailedFormat.whole(first), DetailedFormat.whole(last)))
        }
        if let drift = analysis.kpis.driftPercent {
            facts.append(DetailedFormat.whole(drift) >= 1 ? String(format: T.drift, DetailedFormat.whole(drift)) : T.driftNone)
        }
        facts += [DetailedFindingKind.pauses, .repsConsistency].compactMap { analysis.finding($0)?.text }
        return facts + elevationFacts(analysis.splits)
    }

    private static func blockFacts(_ analysis: DetailedAnalysis, work: BlockWork) -> [String] {
        var facts = [completionFact(analysis)].compactMap { $0 }
        if let prescribed = work.prescribedMeters, prescribed > 0 {
            facts.append(String(format: T.workDone, DetailedFormat.kilometers(work.meters / 1_000), DetailedFormat.kilometers(prescribed / 1_000)))
        }
        let blocks = work.blocks
        for (position, block) in blocks.enumerated() where !block.laps.isEmpty {
            switch block.kind {
            case .warmup, .cooldown:
                facts.append(easyBlockFact(block))
            case .active:
                facts.append(activeBlockFact(block))
            case .recovery:
                guard position > 0, blocks[position - 1].kind == .active,
                      let peak = blocks[position - 1].maxHeartRate, let recovered = block.avgHeartRate else { continue }
                facts.append(String(format: T.recoveryDrop, block.label.lowercased(), peak, recovered, peak - recovered))
            }
        }
        facts += analysis.blockFindings.compactMap { lapFact($0, blocks: blocks) }
        facts += [DetailedFindingKind.pauses, .repsConsistency].compactMap { analysis.finding($0)?.text }
        return facts
    }

    private static func easyBlockFact(_ block: WorkoutBlock) -> String {
        var text = String(format: T.easyBlock, block.label, DetailedFormat.kilometers(block.distance / 1_000))
        if let speed = block.avgSpeed, speed > 0 { text += String(format: T.blockPace, DetailedFormat.pace(1_000 / speed)) }
        if let heartRate = block.avgHeartRate { text += String(format: T.blockHeartRate, heartRate) }
        return text + "."
    }

    private static func activeBlockFact(_ block: WorkoutBlock) -> String {
        var text = String(format: T.easyBlock, block.label, DetailedFormat.kilometers(block.distance / 1_000))
        if let speed = block.avgSpeed, speed > 0 { text += String(format: T.blockPace, DetailedFormat.pace(1_000 / speed)) }
        if case let .speed(low, high)? = block.prescribed?.target, low > 0, high > 0 {
            text += String(format: T.blockTarget, DetailedFormat.pace(1_000 / high), DetailedFormat.pace(1_000 / low))
        }
        if let status = T.blockStatus[block.status] { text += ", " + status }
        if let heartRate = block.avgHeartRate {
            text += block.maxHeartRate.map { String(format: T.blockHeartRateRange, heartRate, $0) } ?? String(format: T.blockHeartRate, heartRate)
        }
        return text + "."
    }

    private static func lapFact(_ finding: Finding, blocks: [WorkoutBlock]) -> String? {
        guard let position = finding.blockOrdinal, blocks.indices.contains(position) else { return nil }
        let label = blocks[position].label.lowercased()
        switch finding.kind {
        case .paceFade:
            guard let fade = finding.facts[FindingFact.fade], let last = finding.facts[FindingFact.lastPace],
                  let middle = finding.facts[FindingFact.medianPace] else { return nil }
            return String(format: T.blockFade, label, DetailedFormat.pace(last), DetailedFormat.whole(fade), DetailedFormat.pace(middle))
        case .cardiacDrift:
            guard let from = finding.facts[FindingFact.fromHR], let to = finding.facts[FindingFact.toHR] else { return nil }
            return String(format: T.blockDrift, label, DetailedFormat.whole(from), DetailedFormat.whole(to))
        default:
            return nil
        }
    }

    private static func elevationFacts(_ splits: [DetailedSplit]) -> [String] {
        let marked = splits.filter { abs($0.paceSeconds - $0.levelPace) >= C.elevationEffectSeconds }
        return marked.prefix(T.maxElevationFacts).map { split in
            let uphill = split.paceSeconds > split.levelPace
            return String(
                format: uphill ? T.climbKm : T.descentKm,
                split.km, DetailedFormat.whole(uphill ? split.climb : split.descent),
                DetailedFormat.pace(split.paceSeconds), DetailedFormat.pace(split.levelPace)
            )
        }
    }
}
