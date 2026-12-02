import Insights
import Testing
import TrainingCore
@testable import trAIning

struct TrainerUpNextTests {
    private static let today = Day(iso: "2026-12-01")!

    private func row(_ iso: String, kind: TrainerDayKind = .easy, status: TrainerDayStatus = .planned, title: String = "Rodagem") -> TrainerDayRow {
        TrainerDayRow(
            workout: TrainerWorkout(day: Day(iso: iso)!, kind: kind, title: title, totalMeters: 9_000, steps: [], rationale: ""),
            status: status, run: nil, isChanged: false
        )
    }

    private func done(_ id: Int64, _ iso: String, kilometers: Double?, isStrength: Bool = false) -> WorkoutRowData {
        var data = WorkoutRowData(
            activityId: id, title: "Corrida", names: ["Corrida"], dayIso: iso, dateText: "", distanceText: nil,
            durationText: nil, paceText: nil, hasPrescription: false, score: nil, kilometers: kilometers,
            zoneShares: [], weekStart: Day(iso: iso)!
        )
        data.isStrength = isStrength
        return data
    }

    @Test func todayNotDoneIsNext() {
        let found = TrainerUpNextFinder.find(rows: [row("2026-12-01", status: .today), row("2026-12-02")], today: Self.today)
        #expect(found?.next.id == "2026-12-01")
        #expect(found?.following?.id == "2026-12-02")
    }

    @Test func todayDoneSkipsToTomorrow() {
        let found = TrainerUpNextFinder.find(
            rows: [row("2026-12-01", status: .done), row("2026-12-02"), row("2026-12-03", kind: .vo2max)], today: Self.today
        )
        #expect(found?.next.id == "2026-12-02")
        #expect(found?.following?.id == "2026-12-03")
    }

    @Test func restDayIsSkipped() {
        let found = TrainerUpNextFinder.find(rows: [row("2026-12-06", kind: .off), row("2026-12-07")], today: Self.today)
        #expect(found?.next.id == "2026-12-07")
        #expect(found?.following == nil)
    }

    @Test func noPendingWorkoutHasNoNext() {
        #expect(TrainerUpNextFinder.find(rows: [row("2026-12-01", status: .done)], today: Self.today) == nil)
    }

    @Test func collapseDayIsTheNextWorkoutDay() {
        let upNext = TrainerUpNext(next: row("2026-12-02"), following: nil)
        #expect(TrainerUpNextFinder.collapseDay(upNext: upNext, today: Self.today).iso == "2026-12-02")
        #expect(TrainerUpNextFinder.collapseDay(upNext: nil, today: Self.today).iso == "2026-12-02")
    }

    @Test func splitSeparatesDaysBeforeTheNext() {
        let items: [TrainerWeekItem] = [
            .plannedDone(row("2026-11-30", status: .done), [done(1, "2026-11-30", kilometers: 9.1)]),
            .plannedDone(row("2026-12-01", status: .done), [done(2, "2026-12-01", kilometers: 11)]),
            .planned(row("2026-12-02")),
        ]
        let split = TrainerUpNextFinder.split(items, before: Day(iso: "2026-12-02")!)
        #expect(split.past.map(\.id) == ["plano-feito-2026-11-30", "plano-feito-2026-12-01"])
        #expect(split.upcoming.map(\.id) == ["plano-2026-12-02"])
        #expect(TrainerUpNextText.doneSummary(split.past) == "Seg e ter feitos · 20,1 km")
    }

    @Test func summaryCountsMissedDays() {
        let items: [TrainerWeekItem] = [
            .plannedDone(row("2026-11-30", status: .done), [done(1, "2026-11-30", kilometers: 9)]),
            .planned(row("2026-12-01", status: .missed)),
            .plannedDone(row("2026-12-02", status: .done), [done(2, "2026-12-02", kilometers: 9), done(3, "2026-12-02", kilometers: nil, isStrength: true)]),
        ]
        #expect(TrainerUpNextText.doneSummary(items) == "Seg a qua · 2 de 3 feitos · 18 km")
        #expect(TrainerUpNextText.doneSummary([]) == nil)
    }

    @Test func whenSaysTodayOrTomorrow() {
        #expect(TrainerUpNextText.when(Self.today, today: Self.today) == "hoje · ter 1/12")
        #expect(TrainerUpNextText.when(Self.today.adding(days: 1), today: Self.today) == "amanhã · qua 2/12")
        #expect(TrainerUpNextText.when(Self.today.adding(days: 2), today: Self.today) == "qui 3/12")
    }

    @Test func goalLineShowsThresholdAndNeeded() {
        #expect(TrainerUpNextText.goalLine(current: 248, needed: 237) == "Limiar 4:08, a meta pede ~3:57")
    }
}
