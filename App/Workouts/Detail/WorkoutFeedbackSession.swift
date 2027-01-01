import FITReader
import Foundation
import Narrative
import WorkoutAnalysis

extension FeedbackSession {
    private typealias C = WorkoutFeedbackConstants

    static func make(
        assessment: WorkoutAssessment, blocks: [WorkoutBlock], workoutName: String?, context: WorkoutFeedbackContext
    ) -> FeedbackSession {
        let all = assessment.positives + assessment.negatives + assessment.attention
        let forgiven = Set(all.filter { $0.kind == .courseDescentFaster }.compactMap(\.blockOrdinal))
        let verdicts = verdicts(blocks, forgiven: forgiven)
        let minor = minorBlockIndices(blocks)
        return FeedbackSession(
            blocks: blocks,
            noun: BlockNaming.workoutNoun(blocks, workoutName: workoutName),
            series: BlockSeriesBuilder.series(blocks).filter { $0.positions.contains { verdicts[$0] != nil } },
            verdicts: verdicts,
            main: verdicts.keys.filter { !minor.contains($0) || verdicts[$0]?.isMissed == true }.sorted(),
            findings: all.filter { isRelevant($0, blocks: blocks) },
            run: incompleteRun(assessment, blocks: blocks, workoutName: workoutName),
            context: context
        )
    }

    var leadSeries: BlockSeries? {
        series.filter { $0.positions.contains(where: main.contains) }.max { distance($0.positions) < distance($1.positions) }
    }

    var drift: Finding? {
        guard main.count <= 1 else { return nil }
        return findings.first { $0.kind == .cardiacDrift }
    }

    var lowerHeartRate: FeedbackLowerHeartRate? {
        let deltas = findings.filter { $0.kind == .lowerHeartRateThanBefore }.compactMap { $0.facts[FindingFact.delta] }
        guard !deltas.isEmpty else { return nil }
        let measured = blocks.indices.filter { blocks[$0].kind == .active && !blocks[$0].strides && blocks[$0].avgHeartRate != nil }
        return FeedbackLowerHeartRate(
            bpm: Int((deltas.reduce(0, +) / Double(deltas.count)).rounded()), blocks: deltas.count, total: measured.count,
            noun: BlockNaming.countedNoun(measured, blocks: blocks, plural: measured.count > 1)
        )
    }

    var isHard: Bool {
        blocks.contains { $0.kind == .active && !$0.strides && ($0.dominantZone ?? 0) >= C.hardZone }
    }

    var hasLowReadiness: Bool {
        findings.contains { $0.kind == .hardOnLowReadiness }
    }

    func positions(_ verdict: BlockVerdict) -> [Int] {
        main.filter { verdicts[$0] == verdict }
    }

    func averagePace(_ positions: [Int]) -> Double? {
        let seconds = positions.reduce(0) { $0 + blocks[$1].seconds }
        let meters = distance(positions)
        return seconds > 0 && meters > 0 ? seconds / (meters / WorkoutConstants.metersPerKilometer) : nil
    }

    func averageHeartRate(_ positions: [Int]) -> Int? {
        let measured = positions.map { blocks[$0] }.filter { $0.avgHeartRate != nil && $0.seconds > 0 }
        let seconds = measured.reduce(0) { $0 + $1.seconds }
        guard seconds > 0 else { return nil }
        return Int((measured.reduce(0) { $0 + Double($1.avgHeartRate ?? 0) * $1.seconds } / seconds).rounded())
    }

    func excess(_ position: Int) -> Int? {
        let block = blocks[position]
        guard case let .speed(low, high)? = block.prescribed?.target, let speed = block.avgSpeed, speed > 0 else { return nil }
        let pace = Self.displayedPace(speed)
        if high > 0, pace < Self.displayedPace(high) { return Self.displayedPace(high) - pace }
        if low > 0, pace > Self.displayedPace(low) { return pace - Self.displayedPace(low) }
        return nil
    }

    func averageExcess(_ positions: [Int]) -> Int? {
        let values = positions.compactMap(excess)
        guard !values.isEmpty else { return nil }
        return Int((Double(values.reduce(0, +)) / Double(values.count)).rounded())
    }

    static func displayedPace(_ speed: Double) -> Int {
        Int((WorkoutConstants.metersPerKilometer / speed).rounded())
    }

    private func distance(_ positions: [Int]) -> Double {
        positions.reduce(0) { $0 + blocks[$1].distance }
    }

    private static func verdicts(_ blocks: [WorkoutBlock], forgiven: Set<Int>) -> [Int: BlockVerdict] {
        let effort = effortRepIndices(blocks)
        return blocks.indices.reduce(into: [:]) { result, position in
            let block = blocks[position]
            guard block.kind == .active, !block.strides, block.prescribed != nil else { return }
            let isEffortDone = effort.contains(position) && block.status == .noTarget
            result[position] = isEffortDone ? .onTarget : verdict(block, isForgiven: forgiven.contains(position))
        }
    }

    private static func verdict(_ block: WorkoutBlock, isForgiven: Bool) -> BlockVerdict? {
        switch block.status {
        case .inTarget: .onTarget
        case .faster: isFasterWithinTolerance(block) ? .passed : isForgiven ? .onTarget : .faster
        case .slower: .slower
        case .aboveTarget: .heartRateAbove
        case .belowTarget: .heartRateBelow
        case .notExecuted: .notExecuted
        case .incomplete: .incomplete
        case .noTarget: nil
        }
    }

    private static func isRelevant(_ finding: Finding, blocks: [WorkoutBlock]) -> Bool {
        if finding.kind == .blockInTarget { return false }
        guard let position = finding.blockOrdinal, blocks.indices.contains(position) else { return true }
        let block = blocks[position]
        switch finding.kind {
        case .blockOffTarget, .courseDescentFaster: return !isFasterWithinTolerance(block)
        case .lowerHeartRateThanBefore: return !block.strides
        default: return !(block.strides && block.kind == .recovery)
        }
    }

    private static func incompleteRun(_ assessment: WorkoutAssessment, blocks: [WorkoutBlock], workoutName: String?) -> FeedbackIncompleteRun? {
        let actives = blocks.indices.filter { blocks[$0].kind == .active }
        guard actives.count == 1, let position = actives.first, blocks[position].status == .incomplete,
              let finding = assessment.negatives.first(where: { $0.kind == .stepIncomplete && $0.blockOrdinal == position }),
              let target = finding.facts[FindingFact.targetDistance], let done = finding.facts[FindingFact.distance],
              let progress = TemplateNarrator.incompleteProgress(finding, blocks: blocks) else { return nil }
        return FeedbackIncompleteRun(
            finding: finding,
            doneKilometers: WorkoutFormat.kilometers(done),
            targetKilometers: (target / WorkoutConstants.metersPerKilometer).formatted(.number.precision(.fractionLength(0 ... 1)).locale(WorkoutFormat.locale)),
            percent: progress.percent,
            noun: BlockNaming.workoutNoun(blocks, workoutName: workoutName) ?? BlockName(text: C.workoutNoun, feminine: false, plural: false)
        )
    }
}
