import FITReader
import Foundation
import WorkoutAnalysis

enum WorkoutFeedbackHeadline {
    private typealias C = WorkoutFeedbackConstants

    static func text(_ session: FeedbackSession) -> String? {
        if let run = session.run { return String(format: C.headlineStoppedFormat, run.doneKilometers, run.targetKilometers) }
        if let race = scoreLoss(session.context.score).flatMap({ C.headlineRaceLosses[$0] }) { return race }
        guard session.isFulfilled else { return missed(session) ?? mostlyGood(session) ?? offTarget(session) }
        if let rise = session.drift?.facts[FindingFact.rise] { return String(format: C.headlineDriftFormat, Int((rise * 100).rounded())) }
        guard !session.main.isEmpty else { return free(session) }
        if let loss = scoreLoss(session.context.score).flatMap({ C.headlineLosses[$0] }) { return loss }
        guard session.main.count == 1, let noun = session.noun else { return C.headlineFulfilled }
        return String(format: C.headlineNounFormat, BlockNaming.capitalized(noun.text))
    }

    static func leadingCount(_ positions: [Int], in main: [Int]) -> Int? {
        let count = positions.count
        return count > 1 && count < main.count && Array(main.prefix(count)) == positions ? count : nil
    }

    static func trailingCount(_ positions: [Int], in main: [Int]) -> Int? {
        let count = positions.count
        return count > 0 && count < main.count && Array(main.suffix(count)) == positions ? count : nil
    }

    static func dominant(_ session: FeedbackSession) -> BlockVerdict? {
        C.deviations.filter { !session.positions($0).isEmpty }.max { session.positions($0).count < session.positions($1).count }
    }

    private static func scoreLoss(_ score: WorkoutScore?) -> ScoreReason? {
        guard let score, score.value < ScoreConstants.strongThreshold else { return nil }
        return score.items
            .filter { $0.maximum > $0.points && $0.reason.map { C.headlineLosses[$0] != nil || C.headlineRaceLosses[$0] != nil } == true }
            .max { $0.maximum - $0.points < $1.maximum - $1.points }?.reason
    }

    private static func free(_ session: FeedbackSession) -> String? {
        let positions = Array(session.blocks.indices)
        guard let pace = session.averagePace(positions) else { return nil }
        let meters = positions.reduce(0) { $0 + session.blocks[$1].distance }
        return String(format: C.headlineFreeFormat, WorkoutFormat.kilometers(meters), WorkoutFormat.clock(pace))
    }

    private static func missed(_ session: FeedbackSession) -> String? {
        let missed = session.main.filter { session.verdicts[$0]?.isMissed == true }
        guard let first = missed.first else { return nil }
        let skipped = session.positions(.notExecuted)
        guard session.main.count > 1 else {
            let name = BlockNaming.single(first, blocks: session.blocks, noun: session.noun)
            return BlockNaming.capitalized("\(name.text) \(WorkoutFeedback.agree(skipped.isEmpty ? C.incomplete : C.notExecuted, name))")
        }
        let noun = BlockNaming.sizedNoun(session.main, blocks: session.blocks, plural: true)
        guard skipped.isEmpty else {
            return String(format: skipped.count == 1 ? C.headlineSkippedOneFormat : C.headlineSkippedFormat, skipped.count, session.main.count, noun)
        }
        return String(format: missed.count == 1 ? C.headlineIncompleteOneFormat : C.headlineIncompleteFormat, missed.count, session.main.count, noun)
    }

    private static func mostlyGood(_ session: FeedbackSession) -> String? {
        let good = session.main.count - session.off.count
        guard session.off.count * C.mostlyGoodRatio <= session.main.count,
              (session.context.score?.value ?? ScoreConstants.perfectScore) >= ScoreConstants.strongThreshold else { return nil }
        return String(format: C.headlineMostlyGoodFormat, good, session.main.count, BlockNaming.countedNoun(session.main, blocks: session.blocks, plural: true))
    }

    private static func offTarget(_ session: FeedbackSession) -> String? {
        guard let verdict = dominant(session) else { return nil }
        let positions = session.positions(verdict)
        let isWhole = positions.count == session.main.count
        let noun = BlockNaming.countedNoun(session.main, blocks: session.blocks, plural: true)
        switch verdict {
        case .faster:
            if isWhole { return C.headlineAllFaster }
            return leadingCount(positions, in: session.main) != nil ? C.headlineStartedFast : String(format: C.headlineFasterFormat, BlockNaming.capitalized(noun))
        case .slower:
            if isWhole { return C.headlineAllSlower }
            guard let last = trailingCount(positions, in: session.main) else {
                return String(format: C.headlineSlowerFormat, positions.count, session.main.count, noun)
            }
            return last == 1 ? C.headlineSlowLast : String(format: C.headlineSlowEndFormat, last)
        case .heartRateAbove: return C.headlineHeartRateAbove
        case .heartRateBelow: return C.headlineHeartRateBelow
        case .onTarget, .passed, .notExecuted, .incomplete: return nil
        }
    }
}
