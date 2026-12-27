import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerDaysChangeTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private var wednesday: Day { monday.adding(days: 2) }
    private var nextMonday: Day { monday.adding(days: 7) }

    private var target: TrainerTarget {
        TrainerTarget(kind: .race, name: "Meia maratona", date: monday.adding(days: 12 * 7 + 5), distanceMeters: 21_097.5, goalSeconds: 5_700)
    }

    private var history: TrainerHistory {
        var runs: [TrainerRun] = []
        for week in 1...4 {
            let start = monday.adding(days: -7 * week)
            let base = Int64(week * 10)
            runs.append(TrainerRun(activityId: base + 1, day: start, meters: 8_000, seconds: 8 * 340, kind: .easy))
            runs.append(TrainerRun(activityId: base + 2, day: start.adding(days: 1), meters: 10_000, seconds: 10 * 262, kind: .tempo))
            runs.append(TrainerRun(activityId: base + 3, day: start.adding(days: 2), meters: 8_000, seconds: 8 * 340, kind: .easy))
            runs.append(TrainerRun(activityId: base + 4, day: start.adding(days: 5), meters: Double(18 - week) * 1_000, seconds: Double(18 - week) * 335, kind: .long))
        }
        return TrainerHistory(runs: runs, predictions: [10_000: 2_580, 5_000: 1_230])
    }

    private func createPlan() -> TrainerPlan {
        TrainerEngine.create(target: target, structure: TrainerEngine.defaultStructure, strength: [], history: history, today: monday, now: now)
    }

    @Test func sundayLongStartsNextWeekAndKeepsTheCurrentOne() throws {
        let plan = createPlan()
        let preference = TrainerDayPreference(runs: 6, optional: true, offDays: [6], longDay: 7)
        let structure = TrainerEngine.suggestedStructure(preference)

        let changed = TrainerEngine.changeDays(plan, preference: preference, structure: structure, history: history, today: wednesday, now: now)

        #expect(changed.dayPreference == preference)
        #expect(changed.structure == structure)
        #expect(changed.versions.count == plan.versions.count + 1)
        #expect(changed.workouts.filter { $0.day < nextMonday } == plan.workouts.filter { $0.day < nextMonday })
        #expect(changed.weeks.first { $0.start == monday } == plan.weeks.first { $0.start == monday })
        let long = try #require(changed.workouts.first { $0.day >= nextMonday && $0.day < nextMonday.adding(days: 7) && $0.kind == .long })
        #expect(long.day == nextMonday.adding(days: 6))
        #expect(changed.versions.last?.changes.allSatisfy { change in change.day.map { $0 >= nextMonday } ?? true } == true)
    }

    @Test func longerEasyRunsAreSavedAsADaysChange() {
        let plan = createPlan()
        let changed = TrainerEngine.changeDays(
            plan, preference: plan.dayPreference, structure: plan.structure, longerEasyRuns: true, history: history, today: wednesday, now: now
        )

        #expect(changed.target.allowsLongerEasyRuns)
        #expect(changed.target.isSameGoal(as: plan.target))
        #expect(changed.versions.last?.summary.contains("tamanho das rodagens") == true)
        #expect(changed.versions.last?.summary.contains("objetivo") == false)
        #expect(changed.workouts.filter { $0.day < nextMonday } == plan.workouts.filter { $0.day < nextMonday })
    }

    @Test func sameDaysChangeNothing() {
        let plan = createPlan()
        let same = TrainerEngine.changeDays(plan, preference: plan.dayPreference, structure: plan.structure, history: history, today: wednesday, now: now)
        #expect(same == plan)
    }
}
