import Foundation
import Insights
import Testing
import LoopCore
@testable import loop

@Suite struct TrainerUpNextAccessoryTextTests {
    private let today = Day(year: 2026, month: 12, day: 19)

    private func long(offset: Int) -> TrainerWorkout {
        TrainerWorkout(day: today.adding(days: offset), kind: .long, title: "", totalMeters: 20_000, steps: [], rationale: "")
    }

    @Test func relativeDayNamesTodayTomorrowAndLaterDays() {
        #expect(TrainerUpNextText.relativeDay(today, today: today) == "hoje")
        #expect(TrainerUpNextText.relativeDay(today.adding(days: 1), today: today) == "amanhã")
        #expect(TrainerUpNextText.relativeDay(today.adding(days: 3), today: today) == "ter 22/12")
    }

    @Test func expandedStartsWithTheCapitalizedDayAndKeepsTheDayLine() {
        let line = TrainerDayLine(title: "Longão · 20 km · 1h35–1h45", detail: "", tags: [])
        #expect(TrainerUpNextText.accessoryExpanded(line, day: today.adding(days: 1), today: today) == "Amanhã · Longão · 20 km · 1h35–1h45")
        #expect(TrainerUpNextText.accessoryExpanded(line, day: today, today: today) == "Hoje · Longão · 20 km · 1h35–1h45")
    }

    @Test func inlineIsShortWithTheDayAtTheEnd() {
        let name = TrainerText.dayName(long(offset: 1))
        #expect(TrainerUpNextText.accessoryInline(long(offset: 1), today: today) == "\(name) 20 km · amanhã")
    }
}
