import FITReader
import Foundation
import Insights
import WorkoutAnalysis

enum WorkoutFeedbackNext {
    private typealias C = WorkoutFeedbackConstants

    static func planned(_ session: FeedbackSession) -> AnalysisNext? {
        guard let next = session.context.next, next.kind != .off, let day = session.context.day, next.day > day else { return nil }
        let today = session.context.today
        let title = switch next.day {
        case today: C.nextToday
        case today.adding(days: 1): C.nextTomorrow
        default: WorkoutDetailConstants.nextTag
        }
        guard let instruction = instruction(next) else { return nil }
        return AnalysisNext(title: title, text: [instruction, reason(session, next: next)].compactMap { $0 }.joined(separator: " "))
    }

    static func tip(_ session: FeedbackSession, firstFix: Finding?) -> String? {
        if let run = session.run { return afterIncomplete(run) }
        if session.main.contains(where: { session.verdicts[$0]?.isMissed == true }) { return C.nextCompleteBlocks }
        if let verdict = WorkoutFeedbackHeadline.dominant(session) { return deviation(verdict, session: session) }
        guard let firstFix else { return session.main.isEmpty ? nil : C.nextRepeat }
        if firstFix.kind == .stepIncomplete { return C.nextCompleteBlocks }
        guard firstFix.kind == .blockOffTarget else { return C.nextTips[firstFix.kind] ?? C.nextRepeat }
        switch firstFix.blockOrdinal.map({ session.blocks[$0].status }) {
        case .faster?: return C.nextFaster
        case .aboveTarget?: return C.nextHeartRateAbove
        case .belowTarget?: return C.nextHeartRateBelow
        default: return C.nextSlower
        }
    }

    static func instruction(_ next: TrainerWorkout) -> String? {
        guard next.name.hasPaceTarget else { return nil }
        let distance = TrainerText.distance(next.totalMeters)
        return String(format: C.nextPlanFormats[next.kind] ?? C.nextPlanEasyFormat, distance, next.name.inline)
    }

    private static func reason(_ session: FeedbackSession, next: TrainerWorkout) -> String? {
        guard next.kind == .easy || next.kind == .optionalEasy else { return nil }
        let subject = session.context.day == session.context.today ? C.reasonToday : C.reasonWorkout
        switch (session.isHard, session.hasLowReadiness) {
        case (true, true): return String(format: C.reasonHardLowFormat, subject)
        case (true, false): return String(format: C.reasonHardFormat, subject)
        case (false, true): return C.reasonLow
        case (false, false): return nil
        }
    }

    private static func deviation(_ verdict: BlockVerdict, session: FeedbackSession) -> String {
        let isSingle = session.main.count == 1
        let pace = session.positions(verdict).first.flatMap { middlePace(session.blocks[$0]) }.map(WorkoutFormat.clock)
        switch verdict {
        case .faster:
            guard let pace else { return C.nextFaster }
            return String(format: isSingle ? C.nextFasterSingleFormat : C.nextFasterFormat, pace)
        case .heartRateAbove: return C.nextHeartRateAbove
        case .heartRateBelow: return C.nextHeartRateBelow
        case .slower, .onTarget, .passed, .notExecuted, .incomplete:
            guard let pace else { return C.nextSlower }
            return String(format: isSingle ? C.nextSlowerSingleFormat : C.nextSlowerFormat, pace)
        }
    }

    private static func middlePace(_ block: WorkoutBlock) -> Double? {
        guard case let .speed(low, high)? = block.prescribed?.target, low > 0, high > 0 else { return nil }
        return Double(FeedbackSession.displayedPace(low) + FeedbackSession.displayedPace(high)) / 2
    }

    private static func afterIncomplete(_ run: FeedbackIncompleteRun) -> String {
        let facts = run.finding.facts
        var steps: [String] = []
        if let slowdown = facts[FindingFact.slowdown] {
            let seconds = max(C.slowStartStep, (slowdown / C.slowStartStep).rounded(.down) * C.slowStartStep)
            steps.append(String(format: C.nextSlowStartFormat, Int(seconds)))
        }
        let kilometer = facts[FindingFact.pauseKilometer] ?? facts[FindingFact.fadeKilometer].map { $0 - C.gelLeadKilometers }
        if let kilometer, (facts[FindingFact.targetDistance] ?? 0) >= C.gelMinimumMeters {
            steps.append(String(format: C.nextGelFormat, max(1, Int(kilometer))))
        }
        if !steps.isEmpty { return C.nextLead + BlockNaming.list(steps) + "." }
        return facts[FindingFact.readiness] != nil ? C.nextReadiness : C.nextCompleteDistance
    }
}
