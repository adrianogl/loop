import Foundation
import Insights
import SwiftUI
import Testing
import LoopCore
@testable import loop

@Suite struct WorkoutCalendarTests {
    private func row(_ id: Int64, _ day: String, km: Double?, strength: Bool = false) -> WorkoutRowData {
        var data = WorkoutRowData(
            activityId: id, title: "x", names: ["x"], dayIso: day, dateText: "", distanceText: nil, durationText: nil, paceText: nil,
            hasPrescription: false, score: nil, kilometers: km, zoneShares: [], weekStart: Day(iso: day)!.weekStart
        )
        data.isStrength = strength
        return data
    }

    @Test func gridStartsOnTheChosenDayAndCoversTheWholeMonth() {
        let november = WeekStart.$scoped.withValue(.sunday) { WorkoutCalendarModel.grid(month: Day(year: 2026, month: 11, day: 1)) }
        #expect(november.count % 7 == 0)
        #expect(november.first == Day(iso: "2026-11-01"))
        #expect(november.last == Day(iso: "2026-12-05"))
        let december = WeekStart.$scoped.withValue(.sunday) { WorkoutCalendarModel.grid(month: Day(year: 2026, month: 12, day: 1)) }
        #expect(december.first == Day(iso: "2026-11-29"))
        #expect(december.last == Day(iso: "2027-01-02"))
        let mondayDecember = WeekStart.$scoped.withValue(.monday) { WorkoutCalendarModel.grid(month: Day(year: 2026, month: 12, day: 1)) }
        #expect(mondayDecember.first == Day(iso: "2026-11-30"))
        #expect(mondayDecember.last == Day(iso: "2027-01-03"))
    }

    private let december = Day(year: 2026, month: 12, day: 1)

    @Test func daysMarkOnlyWhatWasDone() {
        let days = WorkoutCalendarModel.days(rows: [row(1, "2026-11-20", km: 8), row(2, "2026-11-20", km: 4), row(3, "2026-11-20", km: nil, strength: true), row(4, "2026-11-19", km: nil, strength: true)])
        #expect(days["2026-11-20"] == WorkoutCalendarDay(ran: true, strength: true, kilometers: 12))
        #expect(days["2026-11-19"] == WorkoutCalendarDay(ran: false, strength: true))
        #expect(days["2026-11-21"] == nil)
    }

    private func planned(_ day: String, _ kind: TrainerDayKind, status: TrainerDayStatus = .planned, strength: [TrainerStrengthLine] = []) -> WorkoutPlannedItem {
        let workout = TrainerWorkout(day: Day(iso: day)!, kind: kind, title: "", totalMeters: 10_000, steps: [], rationale: "")
        return .trainer(TrainerDayRow(
            workout: workout, status: status, run: nil, isChanged: false, strength: strength, estimate: RunTimeRange(fastest: 2_880, slowest: 3_060)
        ))
    }

    @Test func plannedDaysMarkOnlyWhatIsStillMissing() {
        let line = TrainerStrengthLine(id: UUID(), name: "Superiores", isDone: false)
        let days = WorkoutCalendarModel.days(
            rows: [row(1, "2026-12-22", km: 12)],
            planned: [planned("2026-12-22", .threshold, status: .today, strength: [line]), planned("2026-12-24", .easy), planned("2026-12-25", .off, strength: [line])]
        )
        #expect(days["2026-12-22"] == WorkoutCalendarDay(ran: true, kilometers: 12, plannedStrength: true))
        #expect(days["2026-12-24"] == WorkoutCalendarDay(plannedRun: true))
        #expect(days["2026-12-25"] == WorkoutCalendarDay(plannedStrength: true))
        #expect(WorkoutCalendarModel.kilometers(WorkoutCalendarModel.grid(month: december), month: december, info: days) == 12)
        #expect(WorkoutCalendarText.accessibility(Day(iso: "2026-12-24")!, info: days["2026-12-24"]!) == "Quinta-feira, 24 de dezembro, corrida planejada")
    }

    @Test func plannedLaneNamesTheRunAndTheStrength() {
        let line = TrainerStrengthLine(id: UUID(), name: "Superiores", isDone: false)
        let both = planned("2026-12-24", .easy, strength: [line])
        #expect(WorkoutLaneText.plannedTitle(both) == "Rodagem + Superiores")
        #expect(WorkoutLaneText.plannedDetail(both, fallback: nil) == "10 km · 48–51 min")
        let strengthOnly = planned("2026-12-25", .off, strength: [line])
        #expect(WorkoutLaneText.plannedTitle(strengthOnly) == "Superiores")
        #expect(WorkoutLaneText.plannedDetail(strengthOnly, fallback: nil) == nil)
    }

    @Test func weekTotalsCountOnlyTheMonthAndAddUpToIt() {
        let days = WorkoutCalendarModel.days(rows: [row(1, "2026-11-30", km: 10), row(2, "2026-12-01", km: 8), row(3, "2026-12-08", km: 12)])
        WeekStart.$scoped.withValue(.monday) {
            let totals = WorkoutCalendarModel.weeks(month: december).map { WorkoutCalendarModel.kilometers($0, month: december, info: days) }
            #expect(totals == [8, 12, 0, 0, 0])
            #expect(WorkoutCalendarModel.kilometers(WorkoutCalendarModel.grid(month: december), month: december, info: days) == 20)
        }
    }

    @Test func weekSelectionStaysInsideTheMonth() {
        WeekStart.$scoped.withValue(.monday) {
            let weeks = WorkoutCalendarModel.weeks(month: december)
            #expect(WorkoutCalendarModel.period(week: weeks[0], month: december) == Day(iso: "2026-12-01")!...Day(iso: "2026-12-06")!)
            #expect(WorkoutCalendarModel.period(week: weeks[2], month: december) == Day(iso: "2026-12-14")!...Day(iso: "2026-12-20")!)
        }
    }

    @Test func dragFindsTheDayUnderTheFinger() {
        WeekStart.$scoped.withValue(.monday) {
            func day(_ x: CGFloat, _ y: CGFloat) -> Day? {
                WorkoutCalendarModel.day(at: CGPoint(x: x, y: y), width: 396, cellHeight: 46, month: december)
            }
            #expect(day(10, 10) == nil)
            #expect(day(60, 10) == Day(iso: "2026-12-01"))
            #expect(day(10, 60) == Day(iso: "2026-12-07"))
            #expect(day(390, 60) == Day(iso: "2026-12-13"))
            #expect(day(-20, 60) == Day(iso: "2026-12-07"))
            #expect(day(60, 900) == Day(iso: "2026-12-29"))
        }
    }

    @Test func draggingBackwardsKeepsThePeriodOrdered() {
        let start = Day(iso: "2026-12-18")!, end = Day(iso: "2026-12-07")!
        #expect(WorkoutCalendarModel.period(from: start, to: end) == end...start)
    }

    @Test func periodSummaryAddsRunsAndAveragesPaceByDistance() {
        var first = row(1, "2026-12-07", km: 10); first.movingSeconds = 3_000
        var second = row(2, "2026-12-09", km: 5); second.movingSeconds = 1_200
        let untimed = row(3, "2026-12-10", km: 2)
        let strength = row(4, "2026-12-09", km: nil, strength: true)
        let outside = row(5, "2026-12-20", km: 18)
        let rows = WorkoutCalendarModel.rows([outside, untimed, second, strength, first], in: Day(iso: "2026-12-07")!...Day(iso: "2026-12-10")!)
        let summary = WorkoutCalendarModel.summary(rows)
        #expect(summary == WorkoutPeriodSummary(runs: 3, strength: 1, kilometers: 17, seconds: 4_200, paceSeconds: 280))
        #expect(WorkoutCalendarText.stats(summary).map(\.value) == ["17,0", "3", "1h10", "4:40"])
    }

    @Test func titlesDescribeTheMonthAndThePeriod() {
        let today = Day(iso: "2026-12-22")!
        #expect(WorkoutCalendarText.headline(kilometers: 196.3, month: december, today: today) == ("Dezembro.", "196 km."))
        #expect(WorkoutCalendarText.headline(kilometers: 0, month: Day(year: 2025, month: 12, day: 1), today: today) == ("Dezembro de 2025.", "Sem corrida."))
        #expect(WorkoutCalendarText.title(Day(iso: "2026-12-07")!...Day(iso: "2026-12-18")!) == "7 a 18 de dezembro")
        #expect(WorkoutCalendarText.title(today...today) == "Terça-feira, 22 de dezembro")
    }

    @Test func rowsNameTheKindAndShowDistancePaceAndHeartRate() {
        var run = WorkoutRowData(
            activityId: 1, title: "Longão", names: [], dayIso: "2026-12-20", dateText: "", distanceText: "18,0 km", durationText: "1:29:24", paceText: "4:58 /km",
            hasPrescription: true, kilometers: 18, zoneShares: [], weekStart: Day(iso: "2026-12-14")!
        )
        #expect(WorkoutLaneText.metrics(run) == "18,0 km · 4:58 /km · 1:29:24")
        run.averageHeartRate = 147.6
        #expect(WorkoutLaneText.title(run) == "Longão")
        #expect(WorkoutLaneText.metrics(run) == "18,0 km · 4:58 /km · 148 bpm")
        var strength = row(2, "2026-12-09", km: nil, strength: true)
        strength.movingSeconds = 3_120
        #expect(WorkoutLaneText.title(strength) == "Força")
        #expect(WorkoutLaneText.metrics(strength) == "x · 52 min")
    }

    @Test func plannedRangeCoversTheRestOfTheVisibleMonth() {
        let today = Day(iso: "2026-11-21")!
        #expect(WorkoutCalendarModel.plannedRange(month: Day(year: 2026, month: 11, day: 1), today: today) == today...Day(iso: "2026-11-30")!)
        #expect(WorkoutCalendarModel.plannedRange(month: Day(year: 2026, month: 12, day: 1), today: today) == Day(iso: "2026-12-01")!...Day(iso: "2026-12-31")!)
        #expect(WorkoutCalendarModel.plannedRange(month: Day(year: 2026, month: 10, day: 1), today: today) == nil)
    }

    @Test func changingMonthSelectsTodayOrTheFirstDay() {
        let today = Day(iso: "2026-11-21")!
        #expect(WorkoutCalendarModel.defaultSelection(month: Day(year: 2026, month: 11, day: 1), today: today) == today)
        #expect(WorkoutCalendarModel.defaultSelection(month: Day(year: 2026, month: 12, day: 1), today: today) == Day(iso: "2026-12-01"))
    }

    @Test func monthsShiftAcrossTheYear() {
        #expect(WorkoutCalendarModel.shift(Day(year: 2026, month: 12, day: 1), by: 1) == Day(year: 2027, month: 1, day: 1))
        #expect(WorkoutCalendarModel.shift(Day(year: 2026, month: 1, day: 1), by: -1) == Day(year: 2025, month: 12, day: 1))
    }

    @MainActor @Test func calendarRenders() throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let runs: [(Int, Double)] = [(1, 10), (3, 10.2), (4, 9), (5, 8), (6, 18), (7, 10), (8, 12), (10, 10), (11, 9.4), (12, 10), (13, 19), (14, 10), (15, 11.8), (17, 10), (18, 9.6), (20, 18), (21, 11.3)]
        let rows = runs.map { day, km in
            var data = row(Int64(day), december.adding(days: day - 1).iso, km: km)
            data.movingSeconds = km * 300
            return data
        } + [2, 4, 7, 9, 11].map { row(Int64(100 + $0), december.adding(days: $0 - 1).iso, km: nil, strength: true) }
        let upcoming = [planned("2026-12-22", .threshold, status: .today)] + ["2026-12-24", "2026-12-25", "2026-12-26", "2026-12-27"].map { planned($0, .easy) }
        let days = WorkoutCalendarModel.days(rows: rows, planned: upcoming)
        let today = Day(iso: "2026-12-22")!
        let period = Day(iso: "2026-12-07")!...Day(iso: "2026-12-18")!
        for (scheme, suffix) in [(ColorScheme.dark, "escuro"), (.light, "claro")] {
            let view = VStack(alignment: .leading, spacing: 10) {
                WorkoutMonthHeader(month: .constant(december), kilometers: 196.3, today: today)
                WorkoutCalendarView(month: december, period: .constant(period), days: days, today: today)
                WorkoutPeriodHeader(period: period, summary: WorkoutCalendarModel.summary(WorkoutCalendarModel.rows(rows, in: period))) {}
                PlannedLane(item: upcoming[0], isToday: true)
                PlannedLane(item: upcoming[1], isToday: false)
            }
            .padding(16)
            .frame(width: 390)
            .background(BrandColors.background)
            .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            try image.pngData()?.write(to: URL(filePath: dir).appending(path: "mes-\(suffix).png"))
        }
    }
}
