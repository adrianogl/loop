import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct TrainerWeekOriginalTests {
    private let monday = Day(year: 2026, month: 12, day: 7)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func day(_ offset: Int) -> Day { monday.adding(days: offset) }

    private func workout(_ offset: Int, _ kind: TrainerDayKind, meters: Double = 8_000) -> TrainerWorkout {
        TrainerWorkout(
            day: day(offset), kind: kind, title: "\(kind.rawValue) \(offset)", totalMeters: kind == .off ? 0 : meters, steps: [], rationale: ""
        )
    }

    private func plan() -> TrainerPlan {
        TrainerPlan(
            target: TrainerTarget(kind: .text, name: "Aberto"), structure: TrainerEngine.defaultStructure,
            paces: TrainerPaces(easy: 300, long: 300, threshold: 250, vo2max: 230),
            weeks: [TrainerWeek(index: 1, start: monday, phase: .base, isRecovery: false, plannedMeters: 61_000, longMeters: 18_000, thresholdFocus: "", vo2Focus: "")],
            workouts: [
                workout(0, .easy), workout(1, .threshold, meters: 11_000), workout(2, .easy), workout(3, .vo2max, meters: 10_000),
                workout(4, .optionalEasy, meters: 6_000), workout(5, .long, meters: 18_000), workout(6, .off),
            ],
            versions: []
        )
    }

    private func draft(_ plan: TrainerPlan, today: Int = 2, done: Set<Int> = [0], strength: StrengthPlan? = nil) -> TrainerReorderDraft {
        TrainerEngine.reorderDraft(
            plan, strength: strength, today: day(today), doneDays: Set(done.map(day)), strengthDoneDays: [],
            original: TrainerEngine.weekOriginal(plan, week: monday, history: TrainerHistory(runs: []), today: day(today))
        )!
    }

    private func kinds(_ plan: TrainerPlan) -> [TrainerDayKind] {
        (0..<7).compactMap { offset in plan.workouts.first { $0.day == day(offset) }?.kind }
    }

    private func applied(_ plan: TrainerPlan, today: Int = 2, done: Set<Int> = [0], _ change: (inout TrainerReorderDraft) -> Void) -> TrainerPlan {
        var next = draft(plan, today: today, done: done)
        change(&next)
        return TrainerEngine.reorderWeek(plan, draft: next, now: now)
    }

    @Test func firstChangeKeepsACopyAndLaterOnesDoNotReplaceIt() {
        let once = applied(plan()) { $0.remove(.planned(day(3))) }
        let twice = applied(once) { $0.place(.planned(day(2)), on: day(4)) }

        #expect(once.weekOriginals == [monday: plan().workouts])
        #expect(twice.weekOriginals == [monday: plan().workouts])
    }

    @Test func copySurvivesTheJSONRoundTrip() throws {
        let changed = applied(plan()) { $0.remove(.planned(day(3))) }
        let decoded = try JSONDecoder().decode(TrainerPlan.self, from: JSONEncoder().encode(changed))

        #expect(decoded.weekOriginals == changed.weekOriginals)
    }

    @Test func untouchedPlanDoesNotWriteTheField() throws {
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(plan())) as! [String: Any]

        #expect(json["weekOriginals"] == nil)
    }

    @Test func removedWorkoutStaysOutsideTheWeek() {
        let changed = applied(plan()) { $0.remove(.planned(day(3))) }
        var next = draft(changed)

        #expect(next.trayWorkouts().map(\.kind) == [.threshold, .vo2max])
        #expect(next.tray.last == .original(day(3)))

        next.place(.original(day(3)), on: day(3))
        #expect(kinds(TrainerEngine.reorderWeek(changed, draft: next, now: now)) == kinds(plan()))
    }

    @Test func untouchedWeekHasNothingToRestore() {
        #expect(!TrainerEngine.canRestoreOriginal(draft(plan()), plan: plan(), doneDays: [day(0)]))
    }

    @Test func restoringBringsBackRemovedAndMovedWorkouts() {
        let changed = applied(plan()) {
            $0.place(.planned(day(1)), on: day(3))
            $0.place(.planned(day(4)), on: day(6))
        }
        #expect(kinds(changed) == [.easy, .off, .easy, .threshold, .off, .long, .optionalEasy])

        let start = draft(changed)
        #expect(TrainerEngine.canRestoreOriginal(start, plan: changed, doneDays: [day(0)]))
        let restored = TrainerEngine.restoringOriginal(start, plan: changed, doneDays: [day(0)])
        let result = TrainerEngine.reorderWeek(changed, draft: restored, now: now)

        #expect(restored.tray == [.original(day(1))])
        #expect(restored.missed == [.original(day(1))])
        #expect(result.workouts == plan().workouts)
        #expect(result.weekOriginals.isEmpty)
        #expect(result.weeks == plan().weeks)
    }

    @Test func pastRaceWithoutARunStaysInTheWeek() {
        var raceWeek = plan()
        raceWeek.workouts[5] = workout(5, .race, meters: 15_000)
        let sunday = draft(raceWeek, today: 6, done: [0, 1, 2, 3])
        let doneDays = Set((0...3).map(day))

        #expect(!TrainerEngine.canRestoreOriginal(sunday, plan: raceWeek, doneDays: doneDays))
        let restored = TrainerEngine.restoringOriginal(sunday, plan: raceWeek, doneDays: doneDays)
        #expect(TrainerEngine.reorderWeek(raceWeek, draft: restored, now: now).workouts == raceWeek.workouts)
    }

    @Test(arguments: [true, false]) func changingTrainingDaysKeepsTheWeekRestorable(hasCopy: Bool) {
        var changed = applied(plan()) { $0.place(.planned(day(3)), on: day(4)) }
        let history = TrainerHistory(runs: [])
        if !hasCopy { changed.weekOriginals = [:] }
        let before = TrainerEngine.weekOriginal(changed, week: monday, history: history, today: day(2))
        var structure = changed.structure
        structure[4] = .off
        structure[5] = .easy
        structure[7] = .vo2max

        let next = TrainerEngine.changeDays(
            changed, preference: changed.dayPreference, structure: structure, history: history, today: day(2), now: now
        )

        #expect(next.structure == structure)
        #expect(before != nil)
        #expect(TrainerEngine.weekOriginal(next, week: monday, history: history, today: day(2)) == before)
    }

    @Test func missedWorkoutFromTheOriginalCanGoToAnotherDay() {
        let changed = applied(plan()) { $0.place(.planned(day(1)), on: day(3)) }
        var restored = TrainerEngine.restoringOriginal(draft(changed), plan: changed, doneDays: [day(0)])
        restored.place(.original(day(1)), on: day(3))

        #expect(kinds(TrainerEngine.reorderWeek(changed, draft: restored, now: now)) == [.easy, .off, .easy, .threshold, .optionalEasy, .long, .off])
    }

    @Test func doneWorkoutIsNotRestoredTwice() {
        let changed = applied(plan(), today: 1, done: [0]) { $0.place(.planned(day(3)), on: day(1)) }
        #expect(kinds(changed)[1] == .vo2max)

        let restored = TrainerEngine.restoringOriginal(draft(changed, today: 2, done: [0, 1]), plan: changed, doneDays: [day(0), day(1)])
        let result = TrainerEngine.reorderWeek(changed, draft: restored, now: now)

        #expect(kinds(result) == [.easy, .vo2max, .easy, .off, .optionalEasy, .long, .off])
        #expect(restored.trayWorkouts().map(\.kind) == [.threshold])
    }

    @Test func workoutMovedToAPastDayAndMissedDoesNotDuplicate() {
        let changed = applied(plan(), today: 1, done: [0]) { $0.place(.planned(day(3)), on: day(1)) }
        let restored = TrainerEngine.restoringOriginal(draft(changed), plan: changed, doneDays: [day(0)])

        #expect(kinds(TrainerEngine.reorderWeek(changed, draft: restored, now: now)) == kinds(plan()))
    }

    @Test func strengthGoesBackToItsDay() {
        let session = TrainerStrengthSession(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000005")!, weekday: 5, group: .core, legLoad: .light, name: "Core"
        )
        var strength = StrengthPlan(objective: .strength, sessions: [session], start: monday, validity: .weeks(4), builder: .trainer)
        strength.weekMoves = [StrengthWeekMove(sessionId: session.id, from: day(4), to: nil)]
        let start = draft(plan(), strength: strength)

        #expect(TrainerEngine.canRestoreOriginal(start, plan: plan(), doneDays: [day(0)]))
        #expect(TrainerEngine.restoringOriginal(start, plan: plan(), doneDays: [day(0)]).strength.map(\.day) == [day(4)])
    }

    @Test func swapEditAndPostponeAlsoKeepTheCopy() {
        var edited = workout(3, .vo2max, meters: 12_000)
        edited.title = "VO2 maior"

        #expect(TrainerEngine.editWorkout(plan(), edited, now: now).weekOriginals[monday] == plan().workouts)
        #expect(TrainerEngine.postponeLong(plan(), TrainerLongPostpone(from: day(5), to: day(6)), now: now).weekOriginals[monday] == plan().workouts)
    }

    @Test func alteredWeekWithoutACopyIsRebuiltFromThePlan() {
        let runs = (1...4).flatMap { week -> [TrainerRun] in
            let start = monday.adding(days: -7 * week)
            return [
                TrainerRun(activityId: Int64(week * 10 + 1), day: start, meters: 12_000, seconds: 12 * 330, kind: .easy),
                TrainerRun(activityId: Int64(week * 10 + 2), day: start.adding(days: 1), meters: 11_000, seconds: 11 * 262, kind: .tempo),
                TrainerRun(activityId: Int64(week * 10 + 3), day: start.adding(days: 2), meters: 12_000, seconds: 12 * 330, kind: .easy),
                TrainerRun(activityId: Int64(week * 10 + 4), day: start.adding(days: 5), meters: 18_000, seconds: 18 * 330, kind: .long),
            ]
        }
        let done = TrainerRun(activityId: 99, day: monday, meters: 10_000, seconds: 3_300, kind: .easy)
        let target = TrainerTarget(kind: .race, name: "15 km", date: monday.adding(days: 15 * 7 + 6), distanceMeters: 15_000, goalSeconds: 3_600)
        let created = TrainerEngine.create(
            target: target, structure: TrainerEngine.defaultStructure, strength: [], history: TrainerHistory(runs: runs), today: monday, now: now,
            startMeters: 60_000
        )
        let week = created.workouts.filter { $0.day.isoWeekStart == monday }
        var altered = applied(created) {
            $0.place(.planned(day(1)), on: day(3))
            $0.place(.planned(day(2)), on: day(6))
        }
        #expect(altered.workouts.filter { $0.day.isoWeekStart == monday } != week)
        altered.weekOriginals = [:]

        let rebuilt = TrainerEngine.weekOriginal(altered, week: monday, history: TrainerHistory(runs: runs + [done]), today: day(2))

        #expect(rebuilt?.map(\.kind) == week.map(\.kind))
        #expect(rebuilt?.map(\.title) == week.map(\.title))
        #expect(rebuilt?.map(\.totalMeters) == week.map(\.totalMeters))
    }

    @Test func trainerChangeOfTheSameKindUpdatesTheCopy() {
        var changed = applied(plan()) { $0.remove(.planned(day(3))) }
        var lighter = changed.workouts
        lighter[2].totalMeters = 6_000

        changed.weekOriginals = TrainerEngine.weekOriginals(changed, after: lighter, trigger: .readiness(day: day(2), score: 40))
        #expect(changed.weekOriginals[monday]?[2].totalMeters == 6_000)

        let request = TrainerRequest(category: .pain, text: "dor", from: day(2))
        #expect(TrainerEngine.weekOriginals(applied(plan()) { $0.remove(.planned(day(3))) }, after: lighter, trigger: .request(request)).isEmpty)
    }
}
