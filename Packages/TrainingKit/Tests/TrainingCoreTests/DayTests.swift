import Foundation
import Testing
@testable import TrainingCore

@Test func parsesAndFormatsIso() {
    #expect(Day(iso: "2026-11-07")?.iso == "2026-11-07")
    #expect(Day(iso: "2026-13-01") == nil)
}

@Test func arithmeticCrossesMonths() {
    #expect(Day(year: 2026, month: 10, day: 30).adding(days: 3).iso == "2026-11-02")
    #expect(Day(iso: "2026-01-01")!.days(until: Day(iso: "2026-11-07")!) == 310)
}

@Test func weekStartsOnMonday() {
    #expect(Day(iso: "2026-11-07")!.weekStart.iso == "2026-11-02")
}

@Test func windowsRespectLimit() {
    let w = windows(from: Day(iso: "2026-01-01")!, to: Day(iso: "2026-03-15")!, maxDays: 28)
    #expect(w.count == 3)
    #expect(w.first!.lowerBound.iso == "2026-01-01" && w.first!.upperBound.iso == "2026-01-28")
    #expect(w.last!.upperBound.iso == "2026-03-15")
}

@Test func handlesLeapYears() {
    #expect(Day(iso: "2028-02-29")?.iso == "2028-02-29")
    #expect(Day(iso: "2026-02-29") == nil)
    #expect(Day(iso: "2100-02-29") == nil)
    #expect(Day(iso: "2028-02-28")!.adding(days: 1).iso == "2028-02-29")
    #expect(Day(iso: "2028-01-01")!.days(until: Day(iso: "2029-01-01")!) == 366)
}

@Test func windowsWithSingleOrInvertedRange() {
    let day = Day(iso: "2026-05-10")!
    #expect(windows(from: day, to: day, maxDays: 28) == [day...day])
    #expect(windows(from: day, to: day.adding(days: -1), maxDays: 28).isEmpty)
    #expect(windows(from: day, to: day.adding(days: 5), maxDays: 0).isEmpty)
}

@Test func todayDependsOnTimeZone() {
    let instant = Date(timeIntervalSince1970: 1_794_272_400)
    #expect(Day.today(in: TimeZone(identifier: "UTC")!, now: instant).iso == "2026-11-10")
    #expect(Day.today(in: TimeZone(identifier: "America/Sao_Paulo")!, now: instant).iso == "2026-11-09")
    #expect(Day.today(in: TimeZone(identifier: "Asia/Tokyo")!, now: instant).iso == "2026-11-10")
}

@Test func todayKeepsEachTimeZoneApartOnRepeatedCalls() {
    let instant = Date(timeIntervalSince1970: 1_794_272_400)
    let utc = TimeZone(identifier: "UTC")!
    let saoPaulo = TimeZone(identifier: "America/Sao_Paulo")!
    for _ in 0..<3 {
        #expect(Day.today(in: utc, now: instant).iso == "2026-11-10")
        #expect(Day.today(in: saoPaulo, now: instant).iso == "2026-11-09")
        #expect(Day.today(in: TimeZone(secondsFromGMT: -3 * 3600)!, now: instant).iso == "2026-11-09")
        #expect(Day.today(in: TimeZone(secondsFromGMT: 14 * 3600)!, now: instant).iso == "2026-11-10")
    }
}

@Test func todayGivesTheSameDayFromConcurrentCalls() async {
    let instant = Date(timeIntervalSince1970: 1_794_272_400)
    let zones = ["UTC", "America/Sao_Paulo", "Asia/Tokyo", "Pacific/Honolulu"].map { TimeZone(identifier: $0)! }
    let expected = ["2026-11-10", "2026-11-09", "2026-11-10", "2026-11-09"]
    let results = await withTaskGroup(of: (Int, String).self) { group in
        for index in 0..<200 {
            group.addTask { (index % zones.count, Day.today(in: zones[index % zones.count], now: instant).iso) }
        }
        return await group.reduce(into: [(Int, String)]()) { $0.append($1) }
    }
    #expect(results.count == 200)
    #expect(results.allSatisfy { expected[$0.0] == $0.1 })
}

@Test func weekStartsOnSundayWhenChosen() {
    #expect(Day(iso: "2026-11-07")!.weekStart(startingOn: .sunday).iso == "2026-11-01")
    #expect(Day(iso: "2026-11-08")!.weekStart(startingOn: .sunday).iso == "2026-11-08")
    #expect(Day(iso: "2026-11-08")!.weekStart(startingOn: .monday).iso == "2026-11-02")
    #expect(Day(iso: "2026-11-09")!.weekStart(startingOn: .sunday).iso == "2026-11-08")
}

@Test func weekStartFollowsTheScopedChoice() {
    WeekStart.$scoped.withValue(.sunday) {
        #expect(Day(iso: "2026-11-08")!.weekStart.iso == "2026-11-08")
        #expect(Day(iso: "2026-11-08")!.isoWeekStart.iso == "2026-11-02")
    }
    #expect(Day(iso: "2026-11-08")!.weekStart.iso == "2026-11-02")
}

@Test func isoWeekdayCountsFromMonday() {
    #expect(Day(iso: "2026-11-02")!.isoWeekday == 1)
    #expect(Day(iso: "2026-11-07")!.isoWeekday == 6)
    #expect(Day(iso: "2026-11-08")!.isoWeekday == 7)
}

@Test func weekdayOrderRotatesWithTheChoice() {
    #expect(WeekStart.monday.isoWeekdays == [1, 2, 3, 4, 5, 6, 7])
    #expect(WeekStart.sunday.isoWeekdays == [7, 1, 2, 3, 4, 5, 6])
    #expect(WeekStart.sunday.ordered(["seg", "ter", "qua", "qui", "sex", "sáb", "dom"]).first == "dom")
    #expect(WeekStart.sunday.lastISOWeekday == 6)
    #expect(WeekStart.monday.lastISOWeekday == 7)
    #expect(WeekStart.sunday.calendar.firstWeekday == 1)
    #expect(WeekStart.monday.calendar.firstWeekday == 2)
    #expect(WeekStart.stored("sunday") == .sunday)
    #expect(WeekStart.stored(nil) == .monday)
    #expect(WeekStart.sunday.sorted([1, 3, 7]) == [7, 1, 3])
    #expect(WeekStart.monday.sorted([7, 3, 1]) == [1, 3, 7])
}

@Test func firstDayOnWeekdayStaysInsideTheWeek() {
    let sunday = Day(iso: "2026-11-08")!
    #expect(sunday.firstDay(onISOWeekday: 3).iso == "2026-11-11")
    #expect(sunday.firstDay(onISOWeekday: 7) == sunday)
    #expect(Day(iso: "2026-11-09")!.firstDay(onISOWeekday: 7).iso == "2026-11-15")
}

@Test func mainISOWeekIsTheOneSharingMostDays() {
    #expect(Day(iso: "2026-11-09")!.mainISOWeekStart.iso == "2026-11-09")
    #expect(Day(iso: "2026-11-08")!.mainISOWeekStart.iso == "2026-11-09")
}
