import Foundation
import Insights
import LoopCore
import Projections
import SwiftUI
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

    @Test func comparedPredictionsDropDailyPointsAndProjection() {
        let today = Day(year: 2026, month: 11, day: 18)
        let points = (0..<10).map { (today.adding(days: -$0), 2_400.0 + Double($0)) }.reversed()
        let series = MetricSeries(
            kind: .prediction10k, points: Array(points), movingAverage7: Array(points), normalBand: nil,
            projection: [ProjectionPoint(day: today.adding(days: 1), mid: 2_390, low: 2_380, high: 2_400)],
            raceDayValue: 2_380, stats: MetricStats(current: 2_400, average: 2_404, minimum: 2_400, maximum: 2_409, change: -9),
            monthly: [], lastYear: [(today, 2_590)], reading: ""
        )
        let garmin = GarminPredictionSeries(points: [(today.adding(days: -1), 2_390), (today, 2_382)], lastYear: [(today, 2_396)])

        let chart = MetricChartData.make(series: series, garmin: garmin, markers: [], raceDay: today.adding(days: 30), today: today, compact: false)

        #expect(chart.daily.isEmpty)
        #expect(chart.projection.isEmpty)
        #expect(chart.projectionBand.isEmpty)
        #expect(chart.raceDayPoint == nil)
        #expect(chart.comparesGarmin)
        #expect(chart.garmin.map(\.value) == [2_390, 2_382])
        let selection = chart.selection(at: today.chartDate.addingTimeInterval(3_600))
        #expect(selection == MetricChartSelection(date: today.chartDate, loop: 2_400, garmin: 2_382, loopLastYear: 2_590, garminLastYear: 2_396))
        let other = MetricChartData.make(series: MetricSeries(
            kind: .prediction1k, points: series.points, movingAverage7: series.movingAverage7, normalBand: nil, projection: series.projection,
            raceDayValue: nil, stats: series.stats, monthly: [], lastYear: [], reading: ""
        ), markers: [], raceDay: nil, today: today, compact: false)
        #expect(!other.comparesGarmin)
        #expect(!other.projection.isEmpty)
        #expect(!other.daily.isEmpty)
    }

    @MainActor @Test func detailChartWithGarminRenders() throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let today = Day(year: 2026, month: 11, day: 18)
        let days = (0..<180).map { today.adding(days: -$0) }.reversed()
        func points(_ base: Double, _ slope: Double, wave: Double) -> [ChartPoint] {
            days.enumerated().map { index, day in ChartPoint(date: day.chartDate, value: base - slope * Double(index) + wave * sin(Double(index) / 9)) }
        }
        let chart = MetricChartData(
            kind: .prediction10k, daily: [], average: points(2_560, 0.6, wave: 6), lastYear: points(2_660, 0.4, wave: 8),
            projection: [], projectionBand: [], normalBand: nil, markers: [], raceDayPoint: nil, todayDate: today.chartDate,
            comparesGarmin: true, garmin: points(2_530, 0.55, wave: 10), garminLastYear: points(2_620, 0.3, wave: 5)
        )
        let selection = try #require(chart.selection(at: today.adding(days: -30).chartDate))
        let view = VStack(alignment: .leading, spacing: 8) {
            MetricChartSelectionBalloon(selection: selection)
            MetricChart(data: chart, style: .full)
        }
        .padding(16)
        .frame(width: 440)
        .background(BrandColors.card)
        .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try #require(renderer.uiImage)
        try image.pngData()?.write(to: URL(filePath: dir).appending(path: "garmin-prediction-chart.png"))
    }
}
