import Foundation
import Narrative
import WorkoutAnalysis

private typealias C = DetailedCoachConstants
private typealias T = DetailedCoachText

public enum DetailedCoach {
    public static func sections(for analysis: DetailedAnalysis) -> [DetailedCoachSection] {
        let facts: [DetailedCoachPart: [String]] = [
            .workout: workoutFacts(analysis),
            .context: contextFacts(analysis),
            .history: [DetailedFindingKind.startPace, .readiness, .weekLoad].compactMap { analysis.finding($0)?.text },
            .positive: analysis.findings.filter { $0.tone == .good && $0.kind != .completion }.map(\.text),
            .next: analysis.recommendations.map { String(format: T.recommendation, $0.title, $0.reason) },
        ]
        return DetailedCoachPart.allCases.compactMap { part in
            facts[part].flatMap { $0.isEmpty ? nil : DetailedCoachSection(part: part, facts: $0) }
        }
    }

    public static func generate(_ section: DetailedCoachSection) async -> String? {
        await CoachFeedback.rewrite(facts: section.facts, instructions: C.instructions(for: section.part), limits: C.limits(for: section.part))
    }

    public static func generate(_ section: DetailedCoachSection, generator: any FeedbackGenerator) async -> String? {
        await CoachFeedback.rewrite(
            facts: section.facts, instructions: C.instructions(for: section.part), limits: C.limits(for: section.part), generator: generator
        )
    }

    private static func workoutFacts(_ analysis: DetailedAnalysis) -> [String] {
        if let work = analysis.work { return blockFacts(analysis, work: work) }
        var facts = [analysis.finding(.completion)?.text].compactMap { $0 }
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
        facts += [DetailedFindingKind.fadeKm, .hrDrift, .pauses, .repsConsistency].compactMap { analysis.finding($0)?.text }
        return facts + elevationFacts(analysis.splits)
    }

    private static func blockFacts(_ analysis: DetailedAnalysis, work: BlockWork) -> [String] {
        var facts = [analysis.finding(.completion)?.text].compactMap { $0 }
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

    private static func contextFacts(_ analysis: DetailedAnalysis) -> [String] {
        guard !analysis.similar.isEmpty else { return [] }
        let kpis = analysis.kpis
        var facts = [String(format: T.comparedWith, analysis.similar.count, analysis.windowDays)]
        if let percent = kpis.completionPercent, let mean = kpis.completionAverage {
            facts.append(String(format: T.completionVersus, DetailedFormat.whole(percent), DetailedFormat.whole(mean)))
        }
        if let pace = kpis.workPace, let mean = kpis.workPaceAverage {
            facts.append(String(format: T.workPaceVersus, DetailedFormat.pace(pace), DetailedFormat.pace(mean)))
        }
        if let heartRate = kpis.workHeartRate, let mean = kpis.workHeartRateAverage {
            facts.append(String(format: T.workHeartRateVersus, DetailedFormat.whole(heartRate), DetailedFormat.whole(mean)))
        }
        if let fade = kpis.fadeKm, let mean = kpis.fadeKmAverage {
            facts.append(String(format: T.fadeVersus, fade, DetailedFormat.whole(mean)))
        }
        if let drift = kpis.driftPercent, let mean = kpis.driftAverage {
            facts.append(String(format: T.driftVersus, DetailedFormat.whole(drift), DetailedFormat.whole(mean)))
        }
        return facts
    }
}
