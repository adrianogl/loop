import Foundation
import Insights
import LoopCore
import Metrics
import Testing
@testable import loop

@Suite struct RacesTextTests {
    private static let today = Day(iso: "2026-12-22")!

    @Test func distanceDropsTheZeroDecimal() {
        #expect(RacesText.distanceText(15_000) == "15 km")
        #expect(RacesText.distanceText(21_097.5) == "21,1 km")
        #expect(RacesText.distanceText(7_250) == "7,3 km")
    }

    @Test func dayShowsTheYearOnlyWhenFar() {
        #expect(RacesText.dayText(Day(iso: "2027-04-04")!, today: Self.today) == "4 de abril")
        #expect(RacesText.dayText(Day(iso: "2028-04-02")!, today: Self.today) == "2 de abril de 2028")
        #expect(RacesText.completedDate(Day(iso: "2026-11-22")!, today: Self.today) == "22 de nov")
        #expect(RacesText.completedDate(Day(iso: "2025-07-12")!, today: Self.today) == "12 de jul de 2025")
    }

    @Test func captionJoinsPriorityDateStartAndPlace() {
        let info = RaceInfo(id: UUID(), name: "Prova", day: Day(iso: "2027-04-04")!, distance: 15_000, goalSeconds: 3_600, priority: .a, city: "Curitiba", startTime: "07:30")
        #expect(RacesText.nextCaption(info, dateText: "4 de abril") == "prova A · 4 de abril, 7h30 · 15 km · Curitiba")
        #expect(RacesText.startText("07:00") == "7h")
    }

    @Test func assessmentIsShortAndTargetNamesItsSource() {
        #expect(RacesText.todayAssessment(prediction: 3_713, goal: 3_600) == "hoje 1:01:53 · meta desafiadora")
        #expect(RacesText.todayAssessment(prediction: 3_713, goal: nil) == "hoje 1:01:53")
        #expect(RacesText.todayAssessment(prediction: nil, goal: 3_600) == "sem previsão")
        #expect(RacesText.targetLabel(StrategyTarget(seconds: 3_713, source: .todayPrediction, frozenOn: nil)) == "alvo 1:01:53")
        #expect(RacesText.targetLabel(StrategyTarget(seconds: 3_600, source: .goal, frozenOn: nil)) == "alvo 1:00:00 · meta")
        #expect(RacesText.targetLabel(StrategyTarget(seconds: 3_600, source: .frozen, frozenOn: Day(iso: "2027-04-03"))) == "alvo 1:00:00 · congelado em 03/04")
    }

    @Test func blockReadingSaysHowManyWeeksUntilTheBlock() {
        func reading(_ start: String) -> String {
            RacesText.blockReading(
                block: [BlockWeek(start: Day(iso: start)!, km: 40, projected: true)], today: Self.today, recentAverage: 40, longestRun: nil, longRunTarget: 18_000
            )
        }
        #expect(reading("2027-01-11") == "O bloco de 12 semanas começa em 3 semanas. Você chega com 40 km por semana.")
        #expect(reading("2026-12-28") == "O bloco de 12 semanas começa na semana que vem. Você chega com 40 km por semana.")
    }

    @Test func gradeNeverSignsZero() {
        #expect(RacesText.grade(0.0002) == "0,0%")
        #expect(RacesText.grade(0.004) == "+0,4%")
        #expect(RacesText.kmList([5, 10, 15]) == "km 5, 10 e 15")
    }

    @Test func weekAxisMarksTodayAndTheBlock() {
        let start = Day(iso: "2026-10-26")!
        let weeks = (0..<23).map { BlockWeek(start: start.adding(days: 7 * $0), km: 60, projected: $0 > 8) }
        let labels = RaceAxisBuilder.weeks(weeks, blockStart: Day(iso: "2027-01-11")!, today: Self.today)
        #expect(labels.map(\.text) == ["26/10", "hoje", "bloco, 11/01", "prova"])
        let raceWeek = RaceAxisBuilder.weeks(Array(weeks.suffix(12)), blockStart: weeks[11].start, today: weeks[22].start)
        #expect(raceWeek.map(\.text) == ["bloco, 11/01", "prova"])
    }

    @Test func kilometerAxisSkipsMarksNextToTheEnd() {
        #expect(RaceAxisBuilder.kilometers(15).map(\.text) == ["km 1", "5", "10", "15"])
        #expect(RaceAxisBuilder.kilometers(22).map(\.text) == ["km 1", "5", "10", "15", "22"])
        #expect(RaceAxisBuilder.kilometers(43).map(\.text) == ["km 1", "10", "20", "30", "43"])
    }

    @Test func axisLabelsNeverOverlapNorLeaveTheChart() {
        let widths: [CGFloat] = [36, 30, 70, 36]
        let offsets = RaceAxisLayout.offsets(widths: widths, positions: [0, 0.86, 0.9, 1], total: 300)
        for index in offsets.indices.dropFirst() {
            #expect(offsets[index] >= offsets[index - 1] + widths[index - 1] + RaceAxisConstants.gap)
        }
        #expect(offsets.first == 0)
        #expect(offsets[3] + widths[3] == 300)
    }
}
