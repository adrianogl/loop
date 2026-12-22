import Insights
import Testing
import LoopCore
@testable import loop

@Suite struct WeeklyReportTextTests {
    private static func report(planned: Double?, runCount: ReportCount?, runs: Int, headline: String = "Semana boa") -> WeeklyReport {
        WeeklyReport(
            start: Day(iso: "2026-12-14")!, isCurrentWeek: true, doneKm: 54, runs: runs, plannedKm: planned, adherence: nil, percent: nil, missingKm: nil,
            isComplete: false, days: [], runCount: runCount, quality: nil, long: nil, best: nil, bestCard: nil, race: nil, note: "", headline: headline,
            text: "", notification: ""
        )
    }

    @Test func splitsTheDecimalForTheBigNumber() {
        #expect(WeeklyReportText.splitDecimal(54) == ("54", ",0"))
        #expect(WeeklyReportText.splitDecimal(73.34) == ("73", ",3"))
    }

    @Test func captionUsesPlanAndCountWhenKnown() {
        #expect(WeeklyReportText.volumeCaption(Self.report(planned: 73.3, runCount: ReportCount(done: 5, planned: 6), runs: 5)) == ["de 73,3 km", "5 de 6 treinos"])
        #expect(WeeklyReportText.volumeCaption(Self.report(planned: nil, runCount: nil, runs: 1)) == ["km", "1 corrida"])
        #expect(WeeklyReportText.volumeCaption(Self.report(planned: nil, runCount: nil, runs: 3)) == ["km", "3 corridas"])
        #expect(WeeklyReportText.volumeCaption(Self.report(planned: nil, runCount: nil, runs: 0)) == ["km"])
    }

    @Test func groupTitleNamesTheWeekState() {
        let report = Self.report(planned: nil, runCount: nil, runs: 0)
        #expect(WeeklyReportText.groupTitle(report, isClosed: false).hasSuffix("· em andamento"))
        #expect(WeeklyReportText.groupTitle(report, isClosed: true).hasSuffix("· fechada"))
    }

    @Test func answerEndsWithOnePeriod() {
        #expect(WeeklyReportText.answer(display: nil, report: Self.report(planned: nil, runCount: nil, runs: 0)) == "Semana boa.")
        #expect(WeeklyReportText.answer(display: nil, report: Self.report(planned: nil, runCount: nil, runs: 0, headline: "Semana boa.")) == "Semana boa.")
    }

    @Test func scoreBarsTitleLegendAndAccessibility() {
        let start = Day(iso: "2026-11-16")!
        let bars = (0..<5).map { index in
            PlanScoreBar(start: start.adding(days: index * 7), value: 60 + index * 5, isShown: index == 4, isAboveExpected: index == 2)
        }
        #expect(WeeklyReportText.scoreBarsTitle(bars) == "Últimas 5 semanas")
        #expect(WeeklyReportText.scoreBarsLegend(bars) == "↗\u{FE0E} acima do esperado")
        #expect(WeeklyReportText.scoreBarsLegend(Array(bars.prefix(2))) == nil)
        #expect(WeeklyReportText.scoreBarsAccessibility(bars) == "60, 65, 70, acima do esperado, 75, 80")
    }
}
