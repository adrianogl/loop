import Foundation
import LoopCore

private typealias C = TrainerEngineConstants

extension TrainerEngine {
    static func qualityConfirmation(
        _ miss: TrainerQualityMiss, past: [TrainerWorkout], history: TrainerHistory, today: Day, plan: TrainerPlan?
    ) -> TrainerMissConfirmation? {
        let earlier = past.filter { $0.kind == miss.kind && $0.day < miss.day }.max { $0.day < $1.day }
        if let earlier, status(of: earlier, history: history, today: today, plan: plan).status == .offTarget { return .repeated }
        guard let plan, let week = plan.weeks.last(where: { $0.start <= miss.day }) else { return nil }
        return signalConfirmation(signals(plan: plan, history: history, week: week))
    }

    static func longConfirmation(week: TrainerWeek, plan: TrainerPlan, history: TrainerHistory) -> TrainerMissConfirmation? {
        let previousStart = week.start.adding(days: -C.daysPerWeek)
        let previous = plan.workouts.filter { $0.kind == .long && $0.day >= previousStart && $0.day < week.start }
        for workout in previous {
            guard let run = matchedRun(for: workout, plan: plan, history: history, today: week.start.adding(days: -1)) else { continue }
            let miss = longMiss(workout, run: run, plan: plan)
            if miss.short || miss.paused || miss.fadeKm != nil { return .repeated }
        }
        return signalConfirmation(signals(plan: plan, history: history, week: week))
    }

    static func qualityRaise(
        _ kind: TrainerDayKind, past: [TrainerWorkout], history: TrainerHistory, today: Day, plan: TrainerPlan?
    ) -> TrainerQualityRaise? {
        let sessions = past.filter { workout in
            workout.kind == kind && workout.day <= today && !isGoalPace(workout) && workout.variant != .hills && !inLightWeek(workout.day, plan: plan)
                && status(of: workout, history: history, today: today, plan: plan).status != .today
        }
            .sorted { $0.day < $1.day }
        let recent = Array(sessions.suffix(C.raiseSessions))
        guard recent.count == C.raiseSessions, let first = recent.first, let second = recent.last else { return nil }
        let runs = recent.compactMap { workout -> TrainerRun? in
            let outcome = status(of: workout, history: history, today: today, plan: plan)
            guard outcome.status == .done, let run = outcome.run, let pace = run.blocksPaceSeconds,
                  let middle = middlePace(workout), pace <= min(middle, plan.map { currentPace(kind, in: $0.paces) } ?? middle) else { return nil }
            return run
        }
        guard runs.count == C.raiseSessions, let last = runs.last else { return nil }
        if let comeback = plan?.comeback, first.day < comeback.start, second.day < comeback.end { return nil }
        if let plan, let week = plan.weeks.last(where: { $0.start <= second.day }),
           signals(plan: plan, history: history, week: week).count >= C.confirmationSignals { return nil }
        let sameBlocks = sessions.filter { $0.day < second.day && mainBlockMeters($0) == mainBlockMeters(second) }.last
        if let sameBlocks, let previous = status(of: sameBlocks, history: history, today: today, plan: plan).run,
           let before = previous.blocksHeartRate, let now = last.blocksHeartRate, now > before { return nil }
        return TrainerQualityRaise(kind: kind, first: first.day, second: second.day, firstName: first.name, secondName: second.name)
    }

    private static func currentPace(_ kind: TrainerDayKind, in paces: TrainerPaces) -> Double {
        kind == .threshold ? paces.threshold : paces.vo2max
    }

    private static func inLightWeek(_ day: Day, plan: TrainerPlan?) -> Bool {
        guard let week = plan?.weeks.last(where: { $0.start <= day }) else { return false }
        return week.isRecovery || week.phase == .taper
    }

    private static func isGoalPace(_ workout: TrainerWorkout) -> Bool {
        let methods = [workout.method] + workout.steps.map(\.method)
        return methods.contains { $0 == .goalPace || $0 == .racePace }
    }

    private static func middlePace(_ workout: TrainerWorkout) -> Double? {
        let main = workout.steps.filter(\.isMainWork)
        guard let low = main.compactMap(\.paceLow).min(), let high = main.compactMap(\.paceHigh).max() else { return nil }
        return (low + high) / 2
    }

    private static func mainBlockMeters(_ workout: TrainerWorkout) -> Double? {
        workout.steps.first(where: \.isMainWork)?.meters
    }

    private static func signalConfirmation(_ signals: [TrainerSignal]) -> TrainerMissConfirmation? {
        signals.count >= C.confirmationSignals ? .signals(signals) : nil
    }
}
