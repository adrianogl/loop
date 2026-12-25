import Foundation
import Insights
import LoopCore

extension TrainerModel {
    func startingNextIfDue(_ current: TrainerPlan) -> TrainerPlan {
        guard let next = current.next, TrainerEngine.isNextPlanDue(current, today: currentDay) else { return current }
        let started = TrainerEngine.startingNextPlan(current, history: history, today: currentDay, now: .now)
        guard started != current else { return current }
        let start = max(next.start, currentDay)
        let review = TrainerEngine.finishingReview(current, history: cycleHistory, today: currentDay, nextStart: start)
        archiveCycle(current, review: review, replacement: started, on: start)
        return started
    }

    func previewPlan(_ draft: TrainerPlanDraft) -> TrainerPlanReview {
        let plan = TrainerEngine.create(
            target: draft.target, structure: draft.structure, strength: draft.strength, history: history, today: currentDay, now: .now,
            startMeters: draft.startMeters, peakMeters: draft.peakMeters, lightWeeks: draft.lightWeeks, longMode: draft.longMode,
            dayPreference: draft.dayPreference, paceOverrides: draft.paceOverrides, start: draft.start, hills: draft.hills
        )
        return TrainerPlanReview(draft: draft, plan: plan, today: currentDay)
    }

    var runningPlan: TrainerPlan? {
        guard hasActivePlan, !cycleEnded else { return nil }
        return plan
    }

    func confirm(_ draft: TrainerPlanDraft) async {
        if draft.start > currentDay, runningPlan != nil {
            scheduleNextPlan(draft.next)
            return
        }
        await createPlan(
            target: draft.target, structure: draft.structure, strength: draft.strength, startMeters: draft.startMeters, peakMeters: draft.peakMeters,
            lightWeeks: draft.lightWeeks, longMode: draft.longMode, dayPreference: draft.dayPreference, paceOverrides: draft.paceOverrides,
            start: draft.start, hills: draft.hills
        )
    }

    func scheduleNextPlan(_ next: TrainerNextPlan) {
        guard var current = plan else { return }
        current.next = next
        guard current != plan else { return }
        persist(current)
        pulse(success: !saveFailed)
    }

    func moveNextPlan(to start: Day) {
        guard var next = plan?.next, start > currentDay, next.target.date.map({ start < $0 }) ?? true else { return }
        next.start = start
        scheduleNextPlan(next)
    }

    func cancelNextPlan() {
        guard var current = plan, current.next != nil else { return }
        current.next = nil
        persist(current)
    }

    func startNextPlanNow() async {
        await rewritePlan(kind: .newPlan) { current in
            var current = current
            current.next?.start = currentDay
            return startingNextIfDue(current)
        }
    }

    var keepablePeakMeters: Double? { plan.flatMap { TrainerEngine.keepablePeak($0, today: currentDay) } }

    func keepPeak() async {
        await rewritePlan(kind: .manualEdit) { TrainerEngine.keepingPeak($0, history: history, today: currentDay, now: .now) }
    }

    var closedCycleReview: TrainerCycleReview? {
        cycleReview ?? plan.flatMap { TrainerEngine.renewedCycleReview($0, history: cycleHistory, today: currentDay) }
    }

    var renewal: TrainerCycleRecord? {
        guard let plan, plan.cycle != nil, let record = plan.cycleRecords.last, record.number == plan.cycleNumber - 1,
              let first = plan.firstDay, currentDay < first.adding(days: TrainerConstants.weekdayCount) else { return nil }
        return record
    }

    func suggestedCycleVolumes(focus: TrainerFocus, weeks: Int, structure: [Int: TrainerDayKind], target: TrainerTarget) -> (start: Double, peak: Double) {
        let range = TrainerEngine.volumeRange(structure: structure, paces: plan?.paces ?? previewPaces(), target: target)
        return TrainerEngine.cycleSuggestedVolumes(
            focus: focus, weeks: weeks, normalMeters: normalVolume().meters, comfortableMeters: range.comfortable,
            runs: structure.values.filter { $0 != .off && $0 != .race }.count
        )
    }
}
