import Foundation
import Testing
import TrainingCore
@testable import Insights

@Suite struct TrainerQualityRaiseTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func baseRuns() -> [TrainerRun] {
        (1...4).flatMap { week -> [TrainerRun] in
            let start = monday.adding(days: -7 * week)
            let base = Int64(week * 10)
            return [
                TrainerRun(activityId: base + 1, day: start, meters: 8_000, seconds: 8 * 340, kind: .easy),
                TrainerRun(activityId: base + 2, day: start.adding(days: 1), meters: 10_000, seconds: 10 * 262, kind: .tempo, activeOnTarget: 3, activeTotal: 3),
                TrainerRun(activityId: base + 4, day: start.adding(days: 5), meters: Double(18 - week) * 1_000, seconds: Double(18 - week) * 335, kind: .long),
            ]
        }
    }

    private func plan() -> TrainerPlan {
        let target = TrainerTarget(kind: .race, name: "Meia", date: monday.adding(days: 12 * 7 + 5), distanceMeters: 21_097.5, goalSeconds: 5_700)
        return TrainerEngine.create(
            target: target, structure: TrainerEngine.defaultStructure, strength: [],
            history: TrainerHistory(runs: baseRuns(), readiness: [:], predictions: [10_000: 2_580, 5_000: 1_230]), today: monday, now: now
        )
    }

    private func range(_ workout: TrainerWorkout) -> (low: Double, high: Double)? {
        let main = workout.steps.filter(\.isMainWork)
        guard let low = main.compactMap(\.paceLow).min(), let high = main.compactMap(\.paceHigh).max() else { return nil }
        return (low, high)
    }

    private func sessions(_ plan: TrainerPlan) throws -> [TrainerWorkout] {
        let thresholds = plan.workouts.filter { $0.kind == .threshold && $0.method != .goalPace && $0.method != .racePace }
        try #require(thresholds.count >= 3)
        return Array(thresholds.prefix(3))
    }

    private func history(_ plan: TrainerPlan, fast: [Bool], heartRates: [Double] = [160, 158]) throws -> TrainerHistory {
        let done = try sessions(plan).prefix(fast.count)
        let runs = try zip(done, fast).enumerated().map { index, pair in
            let (workout, isFast) = pair
            let window = try #require(range(workout))
            return TrainerRun(
                activityId: Int64(500 + index), day: workout.day, meters: workout.totalMeters, seconds: workout.totalMeters / 1_000 * 300,
                kind: .tempo, activeOnTarget: 3, activeTotal: 3, blocksPaceSeconds: isFast ? window.low : window.high,
                blocksHeartRate: heartRates[index]
            )
        }
        return TrainerHistory(runs: baseRuns() + runs, readiness: [:], predictions: [10_000: 2_580, 5_000: 1_230])
    }

    @Test func twoSessionsInTheFastHalfRaiseTheNextOne() throws {
        let original = plan()
        let done = try sessions(original)
        let today = done[1].day
        let raise = TrainerEngine.qualityRaise(
            .threshold, past: original.workouts.filter { $0.day <= today }, history: try history(original, fast: [true, true]), today: today, plan: original
        )

        #expect(raise == TrainerQualityRaise(kind: .threshold, first: done[0].day, second: done[1].day))
    }

    @Test func oneSessionInTheSlowHalfKeepsThePace() throws {
        let original = plan()
        let today = try sessions(original)[1].day
        let raise = TrainerEngine.qualityRaise(
            .threshold, past: original.workouts.filter { $0.day <= today }, history: try history(original, fast: [false, true]), today: today, plan: original
        )

        #expect(raise == nil)
    }

    @Test func higherHeartRateOnTheSameBlocksKeepsThePace() throws {
        var original = plan()
        var done = try sessions(original)
        let index = try #require(original.workouts.firstIndex { $0.day == done[1].day })
        original.workouts[index].steps = done[0].steps
        original.workouts[index].totalMeters = done[0].totalMeters
        done = try sessions(original)
        let today = done[1].day
        let raise = TrainerEngine.qualityRaise(
            .threshold, past: original.workouts.filter { $0.day <= today },
            history: try history(original, fast: [true, true], heartRates: [158, 163]), today: today, plan: original
        )

        #expect(raise == nil)
    }

    @Test func theRaiseHoldsOnTheDayOfTheRaisedSession() throws {
        let original = plan()
        let done = try sessions(original)
        let today = done[2].day
        let raise = TrainerEngine.qualityRaise(
            .threshold, past: original.workouts.filter { $0.day <= today }, history: try history(original, fast: [true, true]), today: today, plan: original
        )

        #expect(raise == TrainerQualityRaise(kind: .threshold, first: done[0].day, second: done[1].day))
    }

    @Test func anIsolatedLongFailureOnlyCapsTheNextLong() throws {
        let original = plan()
        let long = try #require(original.workouts.first { $0.kind == .long })
        let week = try #require(original.weeks.last { $0.start <= long.day })
        let closeDay = week.start.adding(days: 6)
        let paused = TrainerRun(activityId: 900, day: long.day, meters: long.totalMeters, seconds: long.totalMeters / 1_000 * 335, kind: .long, pauses: 3)
        var clean = paused
        clean.pauses = 0
        let failed = TrainerEngine.adjust(original, history: TrainerHistory(runs: baseRuns() + [paused]), today: closeDay, now: now, trigger: .weekEnded(week.index))
        let good = TrainerEngine.adjust(original, history: TrainerHistory(runs: baseRuns() + [clean]), today: closeDay, now: now, trigger: .weekEnded(week.index))

        let next = try #require(failed.weeks.firstIndex { $0.index == week.index + 1 })
        #expect(failed.weeks[next].longMeters <= long.totalMeters)
        #expect(failed.heldLongs.isEmpty)
        for index in (next + 1)..<min(next + 4, failed.weeks.count) {
            #expect(failed.weeks[index].longMeters == good.weeks[index].longMeters)
        }
    }

    @Test func aSessionInALightWeekDoesNotRaise() throws {
        var original = plan()
        let done = try sessions(original)
        let index = try #require(original.weeks.lastIndex { $0.start <= done[1].day })
        original.weeks[index].isRecovery = true
        let today = done[1].day
        let raise = TrainerEngine.qualityRaise(
            .threshold, past: original.workouts.filter { $0.day <= today }, history: try history(original, fast: [true, true]), today: today, plan: original
        )

        #expect(raise == nil)
    }

    @Test func theNextSessionIsThreeSecondsFasterWithTheReason() throws {
        let original = plan()
        let done = try sessions(original)
        let today = done[1].day
        let week = try #require(original.weeks.last { $0.start <= today })
        let raised = TrainerEngine.adjust(original, history: try history(original, fast: [true, true]), today: today, now: now, trigger: .weekEnded(week.index))
        let kept = TrainerEngine.adjust(original, history: try history(original, fast: [false, false]), today: today, now: now, trigger: .weekEnded(week.index))

        let next = try #require(raised.workouts.first { $0.kind == .threshold && $0.day > today })
        let reference = try #require(kept.workouts.first { $0.day == next.day })
        let nextRange = try #require(range(next))
        let referenceRange = try #require(range(reference))
        #expect(nextRange.low == referenceRange.low - 3)
        #expect(next.rationale.contains("ficaram na metade rápida da faixa, sem sinais de cansaço na semana. O próximo limiar fica 3 s/km mais rápido."))
    }
}
