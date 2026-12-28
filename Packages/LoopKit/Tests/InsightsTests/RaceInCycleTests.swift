import Foundation
import LoopCore
import Storage
import Testing
@testable import Insights

@Suite struct RaceInCycleTests {
    private static let start = Day(iso: "2026-12-28")!
    private static let race = Day(iso: "2027-04-04")!
    private static let raceId = UUID()
    private static let days = TrainerDayPreference(runs: 6, optional: false, offDays: [7], longDay: 6)

    private func plan(continuous: Bool = true, today: Day = start, from: Day? = nil) -> TrainerPlan {
        let cycle = TrainerCycleSettings(
            focus: .performance, referenceMeters: 10_000, weeks: 12, continuous: continuous, increaseMeters: 5_000, maximumPeakMeters: 95_000
        )
        return TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Ciclo", cycle: cycle), structure: TrainerEngine.suggestedStructure(Self.days), strength: [],
            history: TrainerHistory(runs: []), today: today, now: now, startMeters: 72_000, peakMeters: 85_000, dayPreference: Self.days,
            paceOverrides: [.easy: 300, .long: 300, .threshold: 250], start: from
        )
    }

    private func placement(_ plan: TrainerPlan, _ day: Day) -> RaceCyclePlacement? {
        raceCyclePlacement(plan, raceDay: day, today: Self.start, startingOn: .monday)
    }

    private func notice(_ plan: TrainerPlan, today: String, meters: Double = 15_000) -> RaceCycleNotice? {
        raceCycleNotice(plan, raceId: Self.raceId, raceDay: Self.race, meters: meters, today: Day(iso: today)!, startingOn: .monday)
    }

    private func next(_ id: UUID) -> TrainerNextPlan {
        TrainerNextPlan(
            start: Day(iso: "2027-03-22")!, target: TrainerTarget(kind: .race, name: "Prova", raceId: id, date: Self.race, distanceMeters: 15_000),
            structure: TrainerEngine.defaultStructure, dayPreference: Self.days, startMeters: 72_000, peakMeters: 85_000
        )
    }

    @Test func findsTheWeekInTheCurrentAndForecastCycles() {
        #expect(placement(plan(), Day(iso: "2027-02-14")!) == .week(7, cycle: 1))
        #expect(placement(plan(), Self.race) == .week(2, cycle: 2))
    }

    @Test func raceAfterASingleCycleIsAfterThePlan() {
        #expect(placement(plan(continuous: false), Self.race) == .afterPlan)
        #expect(placement(plan(continuous: false), Day(iso: "2027-02-14")!) == .week(7, cycle: 1))
    }

    @Test func doesNotGuessBeyondTheForecastOrInEntryDays() throws {
        let plan = plan()
        let last = try #require(TrainerEngine.cycleOutlook(plan, today: Self.start).last?.last)
        #expect(placement(plan, last) != nil)
        #expect(placement(plan, last.adding(days: 1)) == nil)
        let entering = self.plan(today: Day(iso: "2026-12-24")!, from: Self.start)
        #expect(placement(entering, Day(iso: "2026-12-27")!) == nil)
    }

    @Test func warnsFromFourWeeksBeforeUntilTheEve() {
        let plan = plan()
        #expect(notice(plan, today: "2027-03-07") == nil)
        #expect(notice(plan, today: "2027-03-08") == RaceCycleNotice(taperWeeks: 2, action: .createPlan))
        #expect(notice(plan, today: "2027-03-29") == RaceCycleNotice(taperWeeks: 2, action: .adjustWeek))
        #expect(notice(plan, today: "2027-04-04") == nil)
        #expect(notice(plan, today: "2027-03-08", meters: 10_000)?.taperWeeks == 1)
    }

    @Test func scheduledPlanForTheSameRaceSilencesTheWarning() {
        var plan = plan()
        plan.next = next(Self.raceId)
        #expect(notice(plan, today: "2027-03-08") == nil)
        plan.next = next(UUID())
        #expect(notice(plan, today: "2027-03-08") != nil)
        #expect(notice(makePlan(), today: "2027-03-08") == nil)
    }

    @Test func doesNotSuggestAPlanOnTheEveOfAMondayRace() {
        let monday = Self.race.adding(days: 1)
        func notice(_ today: Day) -> RaceCycleNotice? {
            raceCycleNotice(plan(), raceId: Self.raceId, raceDay: monday, meters: 15_000, today: today, startingOn: .monday)
        }
        #expect(notice(Self.race) == nil)
        #expect(notice(Self.race.adding(days: -1))?.action == .createPlan)
    }

    @Test func scheduledPlanReplacesThePlacement() {
        var plan = plan()
        plan.next = next(UUID())
        #expect(placement(plan, Self.race) == nil)
        #expect(placement(plan, Day(iso: "2027-03-22")!) == nil)
        #expect(placement(plan, Day(iso: "2027-02-14")!) == .week(7, cycle: 1))
    }

    @Test func targetIsTheNextPriorityAOrTheNearest() {
        func race(_ name: String, _ day: String, _ priority: RacePriority, deleted: Bool = false) -> RaceRecord {
            let record = RaceRecord(name: name, day: day, distance: 10_000, goalSeconds: nil, priority: priority)
            if deleted { record.deletedAt = .now }
            return record
        }
        let near = race("B", "2027-01-10", .b)
        #expect(targetRace(among: [near, race("A", "2027-04-04", .a)], today: Self.start)?.name == "A")
        #expect(targetRace(among: [race("C", "2027-02-10", .c), near], today: Self.start)?.name == "B")
        #expect(targetRace(among: [race("Velha", "2026-11-01", .a), race("Apagada", "2027-01-05", .a, deleted: true)], today: Self.start) == nil)
    }
}
