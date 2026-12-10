import Foundation
import Testing
import TrainingCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerEngineDayOutcomeTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func run(_ id: Int64, _ day: Day, km: Double, pace: Double = 335, kind: RunKind) -> TrainerRun {
        let quality = kind == .tempo || kind == .intervals
        return TrainerRun(
            activityId: id, day: day, meters: km * 1_000, seconds: km * pace, kind: kind, pauses: 0,
            activeOnTarget: quality ? 3 : nil, activeTotal: quality ? 3 : nil
        )
    }

    private func baseHistory() -> [TrainerRun] {
        (1...4).flatMap { week -> [TrainerRun] in
            let start = monday.adding(days: -7 * week)
            let base = Int64(week * 10)
            return [
                run(base + 1, start, km: 8, kind: .easy),
                run(base + 2, start.adding(days: 1), km: 10, pace: 262, kind: .tempo),
                run(base + 3, start.adding(days: 2), km: 8, kind: .easy),
                run(base + 4, start.adding(days: 5), km: Double(18 - week), kind: .long),
            ]
        }
    }

    private func plan() -> TrainerPlan {
        let target = TrainerTarget(kind: .race, name: "Meia", date: monday.adding(days: 12 * 7 + 5), distanceMeters: 21_097.5, goalSeconds: 5_700)
        return TrainerEngine.create(
            target: target, structure: TrainerEngine.defaultStructure, strength: [],
            history: TrainerHistory(runs: baseHistory(), predictions: [10_000: 2_580, 5_000: 1_230]), today: monday, now: now, startMeters: 70_000
        )
    }

    private func weekRuns(_ plan: TrainerPlan, week: Int, moveQuality: Bool, moveLong: Bool) -> [TrainerRun] {
        let start = plan.weeks[week].start
        let workouts = plan.workouts
            .filter { $0.day >= start && $0.day < start.adding(days: 7) && $0.totalMeters > 0 && $0.kind != .optionalEasy }
            .sorted { $0.day < $1.day }
        let quality = workouts.first { $0.kind == .threshold }
        let host = quality?.day.adding(days: 1)
        return workouts.enumerated().compactMap { offset, workout in
            let id = Int64(1_000 + week * 50 + offset)
            if workout.kind == .long {
                return run(id, workout.day.adding(days: moveLong ? 1 : 0), km: workout.totalMeters / 1_000, kind: .long)
            }
            if moveQuality, workout.day == host { return nil }
            if moveQuality, workout.day == quality?.day, let host {
                return run(id, host, km: workout.totalMeters / 1_000, pace: 300, kind: .tempo)
            }
            let isQuality = workout.kind == .threshold || workout.kind == .vo2max
            return run(id, workout.day, km: workout.totalMeters / 1_000, pace: 300, kind: isQuality ? .tempo : .easy)
        }
    }

    @Test func batchMatchesEachDayOnItsOwn() throws {
        let original = plan()
        let runs = baseHistory()
            + weekRuns(original, week: 0, moveQuality: true, moveLong: true)
            + weekRuns(original, week: 1, moveQuality: false, moveLong: false)
            + weekRuns(original, week: 2, moveQuality: false, moveLong: true).filter { $0.day < original.weeks[2].start.adding(days: 4) }
        let history = TrainerHistory(runs: runs, predictions: [10_000: 2_580, 5_000: 1_230])
        let today = original.weeks[2].start.adding(days: 3)

        let batch = TrainerEngine.dayOutcomes(plan: original, history: history, today: today)

        #expect(batch.count == Set(original.workouts.map(\.id)).count)
        for workout in original.workouts {
            #expect(batch[workout.id] == TrainerEngine.dayOutcome(workout, plan: original, history: history, today: today))
        }
        #expect(batch.values.contains { $0.hosted != nil })
        #expect(batch.values.contains { $0.status == .done })
        #expect(batch.values.contains { $0.status == .planned })
    }

    @Test func hostDayKeepsTheMovedWorkout() throws {
        let original = plan()
        let start = original.weeks[0].start
        let threshold = try #require(original.workouts.first { $0.kind == .threshold && $0.day >= start && $0.day < start.adding(days: 7) })
        let host = threshold.day.adding(days: 1)
        let history = TrainerHistory(runs: baseHistory() + weekRuns(original, week: 0, moveQuality: true, moveLong: false))

        let batch = TrainerEngine.dayOutcomes(plan: original, history: history, today: start.adding(days: 6))

        #expect(batch[host.iso]?.hosted?.day == threshold.day)
        #expect(batch[host.iso]?.status == .skipped)
        #expect(batch[threshold.id]?.run?.day == host)
    }
}
