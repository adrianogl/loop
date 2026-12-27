import Foundation
import LoopCore
import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerLightWeekLongTests {
    private enum Miss: CaseIterable { case failed, skipped }
    private static let cases = [false, true].flatMap { cycle in Miss.allCases.flatMap { miss in [false, true].map { (cycle, miss, $0) } } }

    private func start(_ week: Int) -> Day { monday.adding(days: 7 * (week - 1)) }

    private func plan(cycle: Bool) -> TrainerPlan {
        guard cycle else { return makePlan() }
        return TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Performance", cycle: TrainerCycleSettings(
                focus: .performance, referenceMeters: 10_000, weeks: 12, continuous: true, increaseMeters: 5_000, maximumPeakMeters: 70_000
            )),
            structure: TrainerEngine.defaultStructure, strength: [], history: makeHistory(), today: monday, now: now,
            startMeters: 48_000, peakMeters: 60_000
        )
    }

    private func planned(_ plan: TrainerPlan, _ week: Int) throws -> TrainerWorkout {
        try #require(plan.workouts.first { $0.kind == .long && $0.day.isoWeekStart == start(week) })
    }

    private func close(_ original: TrainerPlan, light: Int, miss: Miss?, calmLong: Double? = nil) throws -> TrainerPlan {
        var plan = original
        var history = makeHistory()
        for week in 1...light {
            if week == light, let calmLong {
                let at = try #require(plan.workouts.firstIndex { $0.kind == .long && $0.day.isoWeekStart == start(light) })
                plan.workouts[at].steps = [TrainerStep(kind: .steady, meters: calmLong, paceLow: plan.workouts[at].paceLow, paceHigh: plan.workouts[at].paceHigh)]
                plan.workouts[at].totalMeters = calmLong
                plan.weeks[light - 1].baseLongMeters = plan.weeks[light - 1].baseLongMeters ?? plan.weeks[light - 1].longMeters
                plan.weeks[light - 1].longMeters = calmLong
                #expect(plan.weeks[light - 1].calm)
            }
            for workout in plan.workouts where workout.day.isoWeekStart == start(week) && workout.totalMeters > 0 {
                var meters = workout.totalMeters
                if week == light, workout.kind == .long, let miss {
                    if miss == .skipped { continue }
                    meters *= 0.6
                }
                history.runs.append(TrainerRun(
                    activityId: Int64(7_000 + monday.days(until: workout.day)), day: workout.day, meters: meters,
                    seconds: meters / 1_000 * (workout.paceLow ?? 330), kind: runKind(workout.kind), pauses: TrainerEngine.plannedPauses(of: workout)
                ))
            }
            plan = TrainerEngine.adjust(plan, history: history, today: start(week + 1), now: now, trigger: .weekEnded(week))
        }
        return plan
    }

    @Test(arguments: cases) private func aMissedLongOfALighterWeekKeepsTheNextOneAtTheLastNormalSize(cycle: Bool, miss: Miss, calm: Bool) throws {
        var original = plan(cycle: cycle)
        let light: Int
        if calm {
            light = 2
            original.calmWeeks = [start(light)]
        } else {
            light = try #require(original.weeks.first { $0.isRecovery }).index
        }
        let closed = try close(original, light: light, miss: miss, calmLong: calm ? 8_000 : nil)
        let kept = try close(original, light: light, miss: nil, calmLong: calm ? 8_000 : nil)
        let normal = min(try planned(closed, light - 1).totalMeters, try planned(kept, light + 1).totalMeters)
        #expect(normal > (try planned(closed, light).totalMeters))
        let next = try #require(closed.weeks.first { $0.start == start(light + 1) })
        let repeated = miss == .skipped && calm ? normal - TrainerEngineConstants.longStep : normal
        #expect(next.isRecovery == false)
        #expect(next.longMeters >= repeated)
        #expect(try planned(closed, light + 1).totalMeters >= repeated)
        #expect(closed.heldLongs.values.allSatisfy { $0 >= normal } && closed.cappedLongs.values.allSatisfy { $0 >= normal })
    }

    @Test(arguments: [false, true]) func aMissedLongOfANormalWeekStillHoldsTheNextOne(cycle: Bool) throws {
        let original = plan(cycle: cycle)
        let size = try planned(original, 2).totalMeters
        let closed = try close(original, light: 2, miss: .failed)
        #expect(try planned(closed, 3).totalMeters <= size)
    }
}
