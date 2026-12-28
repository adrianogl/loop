import Testing
@testable import LoopCore

@Suite struct DayWeeksUntilTests {
    @Test(arguments: [
        ("2026-12-28", "2027-04-04", 14), ("2027-01-03", "2027-04-04", 14), ("2027-01-04", "2027-04-04", 13),
        ("2026-12-28", "2027-06-13", 24), ("2027-03-29", "2027-04-04", 1), ("2027-04-04", "2027-04-04", 1), ("2027-04-04", "2027-04-05", 2),
    ])
    func countsTheCurrentWeek(today: String, race: String, weeks: Int) {
        #expect(Day(iso: today)!.calendarWeeks(until: Day(iso: race)!, startingOn: .monday) == weeks)
    }

    @Test func followsTheConfiguredWeekStart() {
        let race = Day(iso: "2027-04-04")!
        #expect(Day(iso: "2027-04-03")!.calendarWeeks(until: race, startingOn: .sunday) == 2)
        #expect(Day(iso: "2027-04-03")!.calendarWeeks(until: race, startingOn: .monday) == 1)
    }
}
