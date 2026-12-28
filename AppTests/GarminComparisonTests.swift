import Foundation
import Insights
import LoopCore
import Testing
@testable import loop

@Suite struct GarminComparisonTests {
    @Test func cardSaysHowGarminComparesWithLoop() {
        #expect(GarminComparisonText.cardGap(-17) == "17 s mais rápida que o loop")
        #expect(GarminComparisonText.cardGap(17.4) == "17 s mais lenta que o loop")
        #expect(GarminComparisonText.cardGap(0.3) == "igual ao loop")
        #expect(GarminComparisonText.cardGap(-75) == "1:15 mais rápida que o loop")
    }

    @Test func todayCellsShowAmountAndDirection() {
        let today = GarminComparisonText.today(loop: 2_455, garmin: 2_438)

        #expect(today == GarminTodayComparison(loop: "40:55", garmin: "40:38", gap: "17 s", caption: "Garmin mais rápida"))
        #expect(GarminComparisonText.today(loop: 2_400, garmin: 2_410)?.caption == "Garmin mais lenta")
        #expect(GarminComparisonText.today(loop: 2_400, garmin: 2_400)?.caption == "iguais")
        #expect(GarminComparisonText.today(loop: 2_400, garmin: nil) == nil)
    }

    @Test func periodRangeInWords() {
        #expect(GarminComparisonText.range(-40 ... -10) == "No período, a Garmin ficou de 10 s a 40 s mais rápida que o loop.")
        #expect(GarminComparisonText.range(5...30) == "No período, a Garmin ficou de 5 s a 30 s mais lenta que o loop.")
        #expect(GarminComparisonText.range(-30...12) == "No período, a diferença variou de 12 s mais lenta a 30 s mais rápida.")
        #expect(GarminComparisonText.range(-20 ... -20) == "No período, a Garmin ficou 20 s mais rápida que o loop.")
        #expect(GarminComparisonText.range(0...0) == "No período, a Garmin ficou igual ao loop.")
        #expect(GarminComparisonText.range(-30...0) == "No período, a Garmin ficou de 0 s a 30 s mais rápida que o loop.")
    }

    @Test func selectionGapAndLastYear() {
        #expect(GarminComparisonText.selectionGap(-18) == "Garmin 18 s mais rápida")
        #expect(GarminComparisonText.selectionGap(9) == "Garmin 9 s mais lenta")
        #expect(GarminComparisonText.lastYear(loop: 2_590, garmin: nil) == GarminLastYearValues(loop: "43:10", garmin: nil))
        #expect(GarminComparisonText.lastYear(loop: nil, garmin: nil) == nil)
    }

    @Test func selectionReadsEveryLineOfTheDay() {
        let today = Day(year: 2026, month: 11, day: 18)
        let garmin = GarminPredictionSeries(points: [(today.adding(days: -1), 2_390), (today, 2_382)], lastYear: [(today, 2_396)])
        let chart = ForecastChartData.make(
            label: "10 km", today: 2_400, history: (0..<10).map { (today.adding(days: $0 - 9), 2_409 - Double($0)) }, events: [], raceDays: [],
            lastYear: [(today, 2_590)], garmin: garmin
        )
        #expect(chart.garmin.map(\.value) == [2_390, 2_382])
        #expect(chart.selection(at: today.chartDate.addingTimeInterval(3_600)) == ForecastSelection(
            date: today.chartDate, loop: 2_400, garmin: 2_382, loopLastYear: 2_590, garminLastYear: 2_396
        ))
    }

    @Test func onlyRollingMetricsDropDailyPoints() {
        let today = Day(year: 2026, month: 11, day: 18)
        let points = (0..<10).map { (today.adding(days: $0 - 9), 180.0 + Double($0)) }
        for (kind, rule) in [(MetricKind.prediction1k, MetricTrendRule.rolling), (.cadence, .runs)] {
            let chart = MetricChartData.make(series: MetricSeries(
                kind: kind, points: points, trend: points, trendRule: rule, normalBand: nil,
                stats: MetricStats(current: nil, average: nil, minimum: nil, maximum: nil, change: nil), monthly: [], lastYear: [], reading: ""
            ), markers: [], today: today, compact: false)
            #expect(chart.daily.isEmpty == (rule == .rolling))
        }
    }
}
