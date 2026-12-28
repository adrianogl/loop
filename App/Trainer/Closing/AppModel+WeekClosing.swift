import Foundation
import Insights
import LoopCore

extension AppModel {
    private typealias C = WeeklyPublishConstants

    var closedWeekHeader: WeekClosingHeader? {
        let start = trainer.lastClosedStart
        let closing = weekClosings.week(start)
        guard WeekClosingRule.isSamePlan(closing, planStamp: WeekClosingRule.planStamp(trainer.plan)) else { return nil }
        let week = trainer.closedWeek
        let cycle = trainer.hasActivePlan ? trainer.cyclePartial(start).map(TrainerCyclePartialText.cardLine) ?? "" : ""
        if let closing {
            return WeekClosingHeader(start: start, title: WeekClosingText.title(closing.number), detail: WeekClosingText.cardDetail(closing) + cycle, closing: closing)
        }
        return week.map { WeekClosingHeader(start: start, title: TrainerVisibleWeekText.title($0), detail: TrainerVisibleWeekText.detail($0) + cycle, closing: nil) }
    }

    func closingKey(_ start: Day) -> WeekClosingKey {
        WeekClosingKey(
            start: start, today: trainer.currentDay, isLast: start == trainer.lastClosedStart, revision: trainer.weekRevision, data: dataToken,
            persists: savesClosing
        )
    }

    func refreshClosing(_ start: Day, now: Date = .now) async {
        guard trainer.isLoaded, start <= trainer.lastClosedStart else { return }
        let key = closingKey(start)
        let copy = weekClosings.saved(start)
        let plan = trainer.plan
        guard WeekClosingRule.recomputes(
            isLast: key.isLast, isInPlan: trainer.closedWeek(start) != nil, copy: copy, planStamp: WeekClosingRule.planStamp(plan), persists: key.persists
        ) else { return }
        await weekClosings.refresh(key, persists: key.persists) { [weak self] in
            guard let self, let closing = await makeClosing(
                start, report: nil, trigger: copy?.payload.trigger, plannedStrength: copy.flatMap(WeekClosingBuilder.plannedStrength), now: now
            ) else { return nil }
            trainer.reloadFromStore()
            weekClosings.reload()
            guard trainer.plan == plan, trainer.closedWeek(start) != nil, weekClosings.saved(start) == copy else { return nil }
            return closing
        }
    }

    private var savesClosing: Bool {
        guard historyComplete, !remoteSync.isEnabled || WeekClosingRule.isRecent(remoteSync.lastPull) else { return false }
        return WeekClosingRule.isRecent(trainer.lastActivitySync())
    }

    func recordClosing(_ decision: WeeklyPublishDecision, report: WeeklyReport?, now: Date) async {
        let start = decision.closedStart
        let copy = weekClosings.saved(start)
        let planStamp = WeekClosingRule.planStamp(trainer.plan)
        guard WeekClosingRule.isSamePlan(copy, planStamp: planStamp),
              let closing = await makeClosing(start, report: report, trigger: decision.trigger, plannedStrength: nil, now: now) else { return }
        trainer.reloadFromStore()
        weekClosings.reload()
        guard WeekClosingRule.planStamp(trainer.plan) == planStamp, weekClosings.saved(start) == copy else { return }
        weekClosings.keep(closing, persists: true)
    }

    private func makeClosing(
        _ start: Day, report: WeeklyReport?, trigger: WeeklyPublishTrigger?, plannedStrength: [WeeklyStrengthPlanned]?, now: Date
    ) async -> WeekClosing? {
        let next = start.adding(days: C.daysPerWeek)
        let report = if let report { report } else { await closedReport(start) }
        guard !Task.isCancelled else { return nil }
        let endedByHand = trainer.plan?.isEndedByHand(week: start.mainISOWeekStart) == true
        let pending = WeeklyPendingEmail(
            week: next.iso, closed: start.iso, trigger: trigger ?? (endedByHand ? .manual : .time), publishedAt: WeekClosingRule.moment(now: now, next: next)
        )
        let input = await closingInput(pending, closed: start, next: next, report: report, text: nil, plannedStrength: plannedStrength)
        let isShareable = await sharesClosing(start)
        guard !Task.isCancelled else { return nil }
        let group = trainer.weekGroups.first { $0.start == start }
        return WeekClosingBuilder.closing(
            input, group: group, difficulty: group.flatMap(trainer.weekDifficulty), longClosed: trainer.closedWeek(start)?.longClosed,
            isShareable: isShareable, planStamp: WeekClosingRule.planStamp(trainer.plan), at: now
        )
    }

    private func sharesClosing(_ start: Day) async -> Bool {
        guard watchKind == .garmin, let history = await sharedHistory() else { return false }
        let last = start.adding(days: C.lastDayOffset)
        let first = min(start.adding(days: -C.loadDays), CalculationHistory.readinessLoad(from: start, to: last).lowerBound)
        return history.sharesRuns(since: first, until: last)
            && history.nights.filter { $0.key >= start && $0.key <= last }.allSatisfy(\.value)
    }
}
