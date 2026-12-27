import Foundation
import Testing
import LoopCore
@testable import Insights

@Suite struct TrainerWeekReorderTests {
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
                workout(4, .optionalEasy, meters: 6_000), workout(5, .long, meters: 18_000), workout(6, .off), workout(7, .easy),
            ],
            versions: []
        )
    }

    private func strengthPlan() -> StrengthPlan {
        let upper = TrainerStrengthSession(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!, weekday: 3, group: .upper, legLoad: .light, name: "Superiores"
        )
        let core = TrainerStrengthSession(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000005")!, weekday: 5, group: .core, legLoad: .light, name: "Mobilidade e core"
        )
        return StrengthPlan(objective: .strength, sessions: [upper, core], start: monday, validity: .weeks(4), builder: .trainer)
    }

    private func draft(strength: StrengthPlan? = nil) -> TrainerReorderDraft {
        TrainerEngine.reorderDraft(plan(), strength: strength, today: day(2), doneDays: [day(0)], strengthDoneDays: [])!
    }

    private func kinds(_ plan: TrainerPlan) -> [TrainerDayKind] {
        (0..<7).compactMap { offset in plan.workouts.first { $0.day == day(offset) }?.kind }
    }

    @Test func draftStartsTodayAndPutsTheMissedWorkoutOutside() {
        let draft = draft()

        #expect(draft.days == [day(2), day(3), day(4), day(5), day(6)])
        #expect(draft.tray == [.planned(day(1))])
        #expect(draft.slots[day(6)] == nil)
        #expect(draft.workout(on: day(5))?.kind == .long)
    }

    @Test func userWeekPlacesMissedThresholdTodayAndLongOnSunday() {
        var draft = draft()
        draft.place(.planned(day(5)), on: day(6))
        draft.place(.planned(day(4)), on: day(5))
        draft.place(.planned(day(3)), on: day(4))
        draft.place(.planned(day(2)), on: day(3))
        draft.place(.planned(day(1)), on: day(2))

        let result = TrainerEngine.reorderWeek(plan(), draft: draft, now: now)

        #expect(kinds(result) == [.easy, .off, .threshold, .easy, .vo2max, .optionalEasy, .long])
        #expect(result.workouts.first { $0.day == day(6) }?.edited == true)
        #expect(result.postponedLongs == [day(5)])
        #expect(result.versions.last?.summary == TrainerEngineText.reorderedWeekSummary)
        #expect(TrainerEngine.reorderWarnings(plan(), draft: draft).isEmpty)
    }

    @Test func earlierLongPostponeSurvivesAReorder() {
        let postponed = TrainerEngine.postponeLong(plan(), TrainerLongPostpone(from: day(5), to: day(6)), now: now)
        var draft = TrainerEngine.reorderDraft(postponed, strength: nil, today: day(2), doneDays: [day(0)], strengthDoneDays: [])!
        draft.place(.planned(day(3)), on: day(2))

        let result = TrainerEngine.reorderWeek(postponed, draft: draft, now: now)

        #expect(TrainerEngine.longPostpone(result, week: day(2)) == TrainerLongPostpone(from: day(5), to: day(6)))
    }

    @Test func strengthMovesOfOtherWeeksAreKept() {
        let lastWeek = StrengthWeekMove(sessionId: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!, from: day(-5), to: nil)
        var base = strengthPlan()
        base.start = day(-7)
        base.weekMoves = [lastWeek]
        var draft = draft(strength: base)
        draft.placeStrength(UUID(uuidString: "00000000-0000-0000-0000-000000000005")!, on: nil)

        let updated = base.replacingWeekMoves(draft.week, with: draft.strengthEntries)

        #expect(updated.weekMoves?.contains(lastWeek) == true)
        #expect(updated.sessions(on: day(-5)).isEmpty)
    }

    @Test func strengthCannotMovePastTheEndOfTheStrengthPlan() {
        let ending = StrengthPlan(
            objective: .strength, sessions: strengthPlan().sessions, start: monday.adding(days: -21), validity: .untilDate(day(3)), builder: .trainer
        )

        #expect(draft(strength: ending).strengthDays == [day(2), day(3)])
    }

    @Test func placingOnAnOccupiedDaySwaps() {
        var draft = draft()
        draft.place(.planned(day(3)), on: day(2))

        #expect(draft.workout(on: day(2))?.kind == .vo2max)
        #expect(draft.workout(on: day(3))?.kind == .easy)
    }

    @Test func trayWorkoutOnOccupiedDaySendsTheOccupantOutside() {
        var draft = draft()
        draft.place(.planned(day(1)), on: day(2))

        #expect(draft.workout(on: day(2))?.kind == .threshold)
        #expect(draft.tray == [.planned(day(2))])
    }

    @Test func removedFutureWorkoutLeavesARestDay() {
        var draft = draft()
        draft.remove(.planned(day(4)))

        let result = TrainerEngine.reorderWeek(plan(), draft: draft, now: now)

        #expect(kinds(result)[4] == .off)
        #expect(result.weeks.first?.plannedMeters == 55_000)
    }

    @Test func missedWorkoutLeftOutsideKeepsItsDay() {
        var draft = draft()
        draft.place(.planned(day(3)), on: day(2))

        let result = TrainerEngine.reorderWeek(plan(), draft: draft, now: now)

        #expect(kinds(result)[1] == .threshold)
    }

    @Test func untouchedDraftDoesNotChangeThePlan() {
        #expect(TrainerEngine.reorderWeek(plan(), draft: draft(), now: now) == plan())
    }

    @Test func qualityOnTheEveOfTheLongWarnsAndOffersSunday() {
        var draft = draft()
        draft.place(.planned(day(3)), on: day(4))

        let warnings = TrainerEngine.reorderWarnings(plan(), draft: draft)

        #expect(warnings.map(\.kind) == [.eveOfLong])
        #expect(warnings.first?.fix == TrainerReorderFix(source: .planned(day(5)), target: day(6), label: "Longão no domingo"))
    }

    @Test func backToBackAndAfterLongWarn() {
        var draft = draft()
        draft.place(.planned(day(1)), on: day(2))
        #expect(TrainerEngine.reorderWarnings(plan(), draft: draft).map(\.kind) == [.backToBack])

        var afterLong = self.draft()
        afterLong.place(.planned(day(5)), on: day(4))
        afterLong.place(.planned(day(3)), on: day(5))
        #expect(TrainerEngine.reorderWarnings(plan(), draft: afterLong).map(\.kind) == [.afterLong])
    }

    @Test func doneAndPastDaysAreNotEditable() {
        let draft = TrainerEngine.reorderDraft(plan(), strength: nil, today: day(2), doneDays: [day(0), day(2)], strengthDoneDays: [])!

        #expect(draft.days == [day(3), day(4), day(5), day(6)])
    }

    @Test func strengthMovesAndLeavesOnlyThisWeek() {
        var draft = draft(strength: strengthPlan())
        draft.placeStrength(UUID(uuidString: "00000000-0000-0000-0000-000000000003")!, on: nil)
        draft.placeStrength(UUID(uuidString: "00000000-0000-0000-0000-000000000005")!, on: day(6))

        let updated = strengthPlan().replacingWeekMoves(draft.week, with: draft.strengthEntries)

        #expect(updated.sessions(on: day(2)).isEmpty)
        #expect(updated.sessions(on: day(4)).isEmpty)
        #expect(updated.sessions(on: day(6)).map(\.name) == ["Mobilidade e core"])
        #expect(updated.sessions(on: day(6)).first?.weekday == 7)
        #expect(updated.sessions(weekStarting: monday).count == 1)
        #expect(updated.sessions(on: day(9)).map(\.name) == ["Superiores"])
        #expect(updated.sessions(on: day(11)).map(\.name) == ["Mobilidade e core"])
    }

    @Test func strengthRemovedFromTheWeekIsNotPlannedInTheStreak() {
        let moved = StrengthPlan(
            objective: .strength, sessions: strengthPlan().sessions, start: monday, validity: .weeks(4), builder: .trainer,
            weekMoves: [StrengthWeekMove(sessionId: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!, from: day(2), to: nil)]
        )
        let week = (0..<7).map(day)

        #expect(PlanStreak.strengthPlanned(PlanStrengthSchedule(mfit: [], plan: moved), days: week) == 1)
        #expect(PlanStreak.strengthPlanned(PlanStrengthSchedule(mfit: [], plan: strengthPlan()), days: week) == 2)
    }

    @Test func oldStrengthPlanJSONDecodesWithoutWeekMoves() throws {
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(strengthPlan())) as! [String: Any]
        json.removeValue(forKey: "weekMoves")
        let decoded = try JSONDecoder().decode(StrengthPlan.self, from: JSONSerialization.data(withJSONObject: json))

        #expect(decoded.weekMoves == nil)
    }
}
