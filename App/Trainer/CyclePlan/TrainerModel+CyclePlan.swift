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
        if let review, let badge = PlanBadges.finished(current, doneShare: review.doneShare, nextStart: start, today: currentDay) {
            recordFinishedPlan(badge)
        }
        return started
    }

    func previewPlan(_ draft: TrainerPlanDraft) -> TrainerPlanReview {
        let plan = draft.plan(history: history, today: currentDay)
        return TrainerPlanReview(draft: draft, plan: plan, today: currentDay)
    }

    func weeklyRunMeters() async -> [Day: Double] {
        let container = container
        return await Task.detached(priority: .utility) {
            TrainerEngine.weeklyRunMeters(GamificationModel.historyActivities(container: container))
        }.value
    }

    func profile(_ request: TrainerPlanProfileRequest) async -> TrainerPlanProfile? {
        let history = history
        let today = currentDay
        return await Task.detached(priority: .userInitiated) {
            TrainerEngine.profile(of: request.draft.plan(history: history, today: today), weeklyMeters: request.weeklyMeters, today: today)
        }.value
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

    func cyclePartial(_ week: Day) -> TrainerCyclePartial? {
        guard let plan, let start = plan.week(displayedFrom: week)?.start else { return nil }
        return TrainerEngine.cyclePartial(plan, week: start, history: cycleHistory, today: currentDay)
    }

    func decide(week: Day, suggestion: TrainerCycleSuggestion, accepted: Bool) async {
        await rewritePlan(kind: .manualEdit) {
            TrainerEngine.deciding($0, week: week, suggestion: suggestion, accepted: accepted, history: history, today: currentDay, now: .now)
        }
    }

    var renewalSuggestion: TrainerCycleSuggestion? { renewal == nil ? nil : plan.flatMap(TrainerEngine.renewalSuggestion) }

    var renewalOffer: TrainerRenewalOffer? {
        renewal == nil ? nil : plan.flatMap { TrainerEngine.renewalOffer($0, history: history, today: currentDay) }
    }

    var canUndoRenewalChoice: Bool { plan.map { TrainerEngine.canUndoRenewalChoice($0, history: history, today: currentDay) } == true }

    func chooseRenewal(_ option: TrainerRenewalOption) async {
        await rewritePlan(kind: .manualEdit) {
            TrainerEngine.choosingRenewal($0, option: option, history: history, today: currentDay, now: .now)
        }
    }

    func undoRenewalChoice() async {
        await rewritePlan(kind: .manualEdit) { TrainerEngine.undoingRenewalChoice($0, history: history, today: currentDay, now: .now) }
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
        let normal = normalVolume()
        return TrainerEngine.cycleSuggestedVolumes(
            focus: focus, weeks: weeks, normalMeters: normal.meters, comfortableMeters: range.comfortable,
            runs: structure.values.filter { $0 != .off && $0 != .race }.count, restartMeters: normal.restartMeters
        )
    }
}
