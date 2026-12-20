import Insights
import Testing
import LoopCore
@testable import loop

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

    @Test func headlineMovesTimeAndTagsToTheCaption() {
        let line = TrainerDayLine(title: "Rodagem · 11 km · 57 min–1h00", detail: "4:50–5:04/km", tags: [
            TrainerDayTag(text: "editado", style: .attention), TrainerDayTag(text: "+ Superiores", style: .strength),
        ])
        #expect(TrainerUpNextText.headline(line, showsDetail: false) == TrainerUpNextHeadline(title: "Rodagem · 11 km", caption: "57 min–1h00 · editado · + Superiores"))
        #expect(TrainerUpNextText.headline(line, showsDetail: true).caption == "57 min–1h00 · 4:50–5:04/km · editado · + Superiores")
        #expect(TrainerUpNextText.headline(TrainerDayLine(title: "Rodagem · 8 km", detail: "", tags: []), showsDetail: true) == TrainerUpNextHeadline(title: "Rodagem · 8 km", caption: ""))
    }

    @Test func stepSplitsLabelAndValue() {
        let step = TrainerStepRow(id: 0, kind: .work, title: "6× 100 m · 3:40–3:46", detail: "", subtitle: "22–23 s", time: RunTimeRange(fastest: 22, slowest: 23))
        #expect(TrainerUpNextText.stepParts(step) == ("6× 100 m", "3:40–3:46 · 22–23 s"))
        #expect(TrainerUpNextText.stepParts(TrainerStepRow(id: 1, kind: .recovery, title: "Descanso parado · 1:00", detail: "")) == ("Descanso parado", "1:00"))
        #expect(TrainerUpNextText.weekGroupTitle("Próximas semanas", count: 13) == "Próximas semanas · 13")
    }

    @Test func goalLineShowsThresholdAndNeeded() {
        #expect(TrainerUpNextText.goalLine(current: 248, needed: 237, behind: true) == "! Limiar 4:08, a meta pede ~3:57")
        #expect(TrainerUpNextText.goalLine(current: 230, needed: 237, behind: false) == "✓ Limiar 3:50, a meta pede ~3:57")
    }
}
