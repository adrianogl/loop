import Insights
import LoopCore

extension TrainerModel {
    var detectedDoneSwap: (swap: TrainerDoneSwap, initial: TrainerReorderDraft)? {
        guard isLoaded, historyReady(), hasActivePlan, let plan, let draft = reorderDraft(plan, original: nil, allowsNoDays: true),
              let swap = TrainerEngine.detectedDoneSwap(plan, draft: draft, history: history, today: currentDay, kept: keptDoneSwapDays) else { return nil }
        return (swap, draft)
    }

    func doneSwap(on day: Day, choice: TrainerDoneChoice, draft: TrainerReorderDraft) -> TrainerDoneSwap? {
        plan.flatMap { TrainerEngine.doneSwap($0, draft: draft, on: day, choice: choice, history: history, today: currentDay) }
    }

    func canChangeDone(_ row: TrainerDayRow) -> Bool {
        let day = row.workout.day
        return hasActivePlan && historyReady() && row.hosted == nil && row.workout.kind != .race
            && day <= currentDay && day.isoWeekStart == currentDay.isoWeekStart && doneDays.contains(day)
    }

    func isReplacedDone(_ day: Day) -> Bool {
        doneDays.contains(day) && plan?.replacedDays.contains(day) == true
    }
}
