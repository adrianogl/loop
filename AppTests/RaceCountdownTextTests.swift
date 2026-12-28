import LoopCore
import Testing
@testable import loop

@Suite struct RaceCountdownTextTests {
    @Test(arguments: [
        ("2026-12-28", "2027-04-04", "14", " semanas", "97 dias", "prova em 14 semanas"),
        ("2027-03-30", "2027-04-04", "é domingo", "", "5 dias", "prova domingo"),
        ("2027-04-03", "2027-04-04", "é amanhã", "", nil, "prova amanhã"),
        ("2027-04-04", "2027-04-05", "é amanhã", "", nil, "prova amanhã"),
        ("2027-04-04", "2027-04-04", "é hoje", "", nil, "prova hoje"),
    ] as [(String, String, String, String, String?, String)])
    func countdown(today: String, race: String, value: String, unit: String, days: String?, plan: String) {
        let today = Day(iso: today)!
        let race = Day(iso: race)!
        let number = RaceCountdownText.number(today: today, race: race, startingOn: .monday)
        #expect(number.value == value)
        #expect(number.unit == unit)
        #expect(RaceCountdownText.days(today: today, race: race) == days)
        #expect(RaceCountdownText.plan(today: today, race: race, startingOn: .monday) == plan)
    }

    @Test func listKeepsTheWeeksWhenTheWeatherReplacesTheDays() {
        #expect(RaceCountdownText.list(weeks: 14, days: 97, weather: nil) == "14 semanas · 97 dias")
        #expect(RaceCountdownText.list(weeks: 2, days: 9, weather: "18°") == "2 semanas · 18°")
    }

    @Test func listShowsOnlyDaysInTheRaceWeek() {
        #expect(RaceCountdownText.list(weeks: 1, days: 5, weather: nil) == "5 dias")
        #expect(RaceCountdownText.list(weeks: 1, days: 5, weather: "18°") == "18°")
        #expect(RaceCountdownText.list(weeks: 2, days: 1, weather: nil) == "amanhã")
    }

    @Test func titleJoinsWeeksAndDays() {
        #expect(RaceCountdownText.title(weeks: 14, days: 97) == "em 14 semanas, 97 dias")
        #expect(RaceCountdownText.title(weeks: 1, days: 5) == "em 5 dias")
        #expect(RaceCountdownText.title(weeks: 2, days: 1) == "amanhã")
    }

    @Test func targetCarriesTheWeeks() {
        let info = RaceInfo(id: .init(), name: "Prova", day: Day(iso: "2027-04-04")!, distance: 15_000, goalSeconds: nil, priority: .a, city: nil, startTime: nil)
        let today = Day(iso: "2026-12-28")!
        let target = RaceTargetBuilder.target(info, prediction: nil, today: today)
        #expect(target.weeks == today.calendarWeeks(until: info.day))
        #expect(RacesText.timelineCaption(target, weather: nil) == "15 km · \(target.weeks) semanas · 97 dias")
    }
}
