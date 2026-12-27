import Foundation
import Insights
import MFIT
import LoopCore

@MainActor
enum WorkoutSender {
    static func send(trainer: TrainerModel, today: Day) {
        let plans = plans(trainer: trainer, today: today)
        guard let data = try? LiveStrengthWatch.message(plans) else { return }
        let keepFrom = today.adding(days: -StrengthLiveConstants.plansKeptDays).iso
        WatchLink.shared.sendPlans(data) {
            StrengthLiveStore().rememberSentPlans(plans, keepFrom: keepFrom)
            StrengthLiveModel.shared.plansChanged()
        }
    }

    static func plans(trainer: TrainerModel, today: Day) -> [LiveStrengthPlan] {
        let inputs = WorkoutSenderInputs()
        return (0..<WatchLinkConstants.daysToSend).compactMap { offset in
            plan(for: today.adding(days: offset), trainer: trainer, inputs: inputs)
        }
    }

    static func today(trainer: TrainerModel, day: Day) -> LiveStrengthPlan? {
        plan(for: day, trainer: trainer, inputs: WorkoutSenderInputs())
    }

    static func isOnWatch(_ plan: LiveStrengthPlan) -> Bool {
        StrengthLiveStore().sentPlan(version: LiveStrengthWatch.version(plan)) != nil
    }

    static func resend(trainer: TrainerModel, today: Day) {
        WatchLink.shared.forgetSentPlans()
        send(trainer: trainer, today: today)
    }

    static func nextDay(of plan: LiveStrengthPlan, trainer: TrainerModel, after day: Day) -> Day? {
        let inputs = WorkoutSenderInputs()
        return (1...StrengthLiveConstants.nextSearchDays).lazy.map { day.adding(days: $0) }.first { candidate in
            guard let next = Self.plan(for: candidate, trainer: trainer, inputs: inputs) else { return false }
            return next.source == plan.source && next.title == plan.title && (plan.sourceId == nil || next.sourceId == plan.sourceId)
        }
    }

    private static func plan(for day: Day, trainer: TrainerModel, inputs: WorkoutSenderInputs) -> LiveStrengthPlan? {
        let cache = inputs.cache
        let bodyweight = inputs.bodyweight
        let mfit = trainer.replacesMFIT(on: day) ? nil : StrengthSchedule().workouts(cache.program, from: day, through: day).first
        if let mfit {
            let reader = LiveStrengthMFITReader(loadKey: MFITParser.exerciseKey, target: MFITParser.target)
            return LiveStrengthPlans.from(
                mfit: mfit, reader: reader, history: LiveStrengthWatch.history(inputs.loads, before: day.iso),
                records: inputs.records.mapValues { $0.filter { ($0.day ?? "") < day.iso } },
                isRecoveryWeek: trainer.isRecoveryWeek(day), bodyweight: bodyweight
            )
        }
        guard let session = trainer.trainerSessions(on: day).first,
              let generated = trainer.strengthWorkout(sessionId: session.id, day: day, prefs: inputs.prefs, cache: cache) else { return nil }
        return LiveStrengthPlans.from(
            trainer: generated, day: day.iso, title: TrainerStrengthText.focusName(generated.group),
            history: TrainerStrengthContextBuilder.lastSets(cache.loads, before: day.iso),
            bodyweight: bodyweight
        )
    }
}
