import Foundation
import Insights
import LoopCore

enum TrainerCycleArchiver {
    static func finished(_ previous: TrainerPlan, afterPeakMeters: Double) -> [TrainerCycleSummary] {
        let peaks = previous.cycleRecords.dropFirst().map(\.peakMeters) + [previous.peakMeters ?? afterPeakMeters]
        return zip(previous.cycleRecords, peaks).map { record, after in
            TrainerCycleSummary(
                title: TrainerCyclePlanText.info(record.focus).name, first: record.first, last: record.last, verdict: record.verdict,
                beforePeakMeters: record.peakMeters, afterPeakMeters: after
            )
        }
    }

    static func summaries(
        _ previous: TrainerPlan, review: TrainerCycleReview?, replacement: TrainerPlan, afterPeakMeters: Double, history: TrainerHistory, start: Day
    ) -> [TrainerCycleSummary] {
        let finished = Self.finished(previous, afterPeakMeters: afterPeakMeters)
        guard let first = previous.firstDay else { return finished }
        let current = review.flatMap { $0.first >= first && !$0.weeks.isEmpty ? $0 : nil }
        let closed = current.map { review in
            TrainerCycleSummary(
                title: TrainerText.targetTitle(previous.target), first: review.first, last: review.last, verdict: review.verdict,
                beforePeakMeters: review.currentPeakMeters, afterPeakMeters: afterPeakMeters, resultSeconds: review.raceSeconds
            )
        }
        return finished + [closed, replaced(previous, after: current?.last, replacement: replacement, afterPeakMeters: afterPeakMeters, start: start)].compactMap { $0 }
    }

    private static func replaced(
        _ previous: TrainerPlan, after closed: Day?, replacement: TrainerPlan, afterPeakMeters: Double, start: Day
    ) -> TrainerCycleSummary? {
        guard previous.endedOn == nil, let planned = previous.firstDay, let planEnd = previous.lastDay else { return nil }
        let first = max(planned, closed?.adding(days: 1) ?? planned)
        let last = start.adding(days: -1)
        guard first <= last, last < planEnd, previous.target.date.map({ last < $0 }) ?? true else { return nil }
        let weeks = previous.ownWeeks.filter { $0.start >= first }
        return TrainerCycleSummary(
            title: TrainerPlanReviewText.planName(previous), first: first, last: last, verdict: .keep,
            beforePeakMeters: previous.peakMeters ?? afterPeakMeters, afterPeakMeters: afterPeakMeters,
            doneWeeks: weeks.filter { $0.start.adding(days: TrainerConstants.weekdayCount - 1) <= last }.count, totalWeeks: weeks.count,
            replacedBy: TrainerPlanReviewText.planName(replacement)
        )
    }
}
