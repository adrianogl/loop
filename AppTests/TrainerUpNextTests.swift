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

    @Test func boardStatusUsesSymbolsAndWords() {
        #expect(TrainerWeekBoardText.status(row("2026-11-30", status: .done), today: Self.today)?.text == "✓")
        #expect(TrainerWeekBoardText.status(row("2026-11-30", status: .missed), today: Self.today)?.text == "! " + TrainerText.missedStatus)
        #expect(TrainerWeekBoardText.status(row("2026-11-30", status: .skipped), today: Self.today)?.text == "= " + TrainerText.skippedStatus)
        #expect(TrainerWeekBoardText.status(row("2026-12-01", status: .today), today: Self.today)?.tone == .good)
        #expect(TrainerWeekBoardText.status(row("2026-12-02"), today: Self.today) == nil)
        #expect(TrainerWeekBoardText.status(row("2026-12-01", kind: .off), today: Self.today)?.text == TrainerText.todayStatus)
    }

    @Test func boardFallsBackToIntensityByKind() {
        #expect(TrainerWeekBoardText.fallbackIntensity(.threshold) == .hard)
        #expect(TrainerWeekBoardText.fallbackIntensity(.long) == .moderate)
        #expect(TrainerWeekBoardText.fallbackIntensity(.easy) == .light)
        #expect(TrainerWeekBoardText.fallbackIntensity(.off) == nil)
    }

    @Test func boardVolumeComparesDoneWithPlanned() {
        #expect(TrainerWeekBoardText.volume(doneKilometers: 54, planned: 73.3) == "54,0 de 73,3 km")
        #expect(TrainerWeekBoardText.volume(doneKilometers: 0, planned: nil) == nil)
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
    }

    @Test func goalLaneShowsThresholdNeededAndGap() {
        #expect(TrainerPlanPageText.thresholdLine(current: 250, needed: 237) == "Limiar 4:10 · a meta pede ~3:57")
        #expect(TrainerPlanPageText.thresholdGap(current: 250, needed: 237) == "! 13 s")
        #expect(TrainerPlanPageText.thresholdGap(current: 230, needed: 237) == nil)
    }

    @Test func captionAddsTheFollowingWorkout() {
        let following = row("2026-12-02", kind: .threshold, title: "Limiar")
        #expect(TrainerUpNextText.caption("58 min–1h01", following: following).hasPrefix("58 min–1h01 · depois: qua, "))
        #expect(TrainerUpNextText.caption("", following: nil) == "")
    }
}
