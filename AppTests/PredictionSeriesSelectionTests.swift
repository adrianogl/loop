import Foundation
import Insights
import LoopCore
import SwiftUI
import Testing
@testable import loop

@Suite struct PredictionSeriesSelectionTests {
    private static let allSeries = Set(PredictionSeries.allCases)

    @Test func standardShowsLoopGarminAndRacesWithoutLastYear() {
        #expect(PredictionSeriesSelection.standard.shown == [.loop, .garmin, .races])
        #expect(PredictionSeriesSelection(stored: "").shown == [.loop, .garmin, .races])
    }

    @Test func storedValueRoundTrips() {
        let selection = PredictionSeriesSelection(shown: [.garminLastYear, .loop])
        #expect(selection.stored == "loop,garminLastYear")
        #expect(PredictionSeriesSelection(stored: selection.stored) == selection)
    }

    @Test func storedValueWithoutLinesFallsBackToStandard() {
        #expect(PredictionSeriesSelection(stored: "races") == .standard)
        #expect(PredictionSeriesSelection(stored: "x,y") == .standard)
        #expect(PredictionSeriesSelection(stored: "loopLastYear,desconhecida").shown == [.loopLastYear])
    }

    @Test func togglingTurnsSeriesOnAndOff() {
        let standard = PredictionSeriesSelection.standard
        #expect(standard.toggling(.garmin, available: Self.allSeries).shown == [.loop, .races])
        #expect(standard.toggling(.loopLastYear, available: Self.allSeries).shown == [.loop, .garmin, .loopLastYear, .races])
        #expect(standard.toggling(.races, available: Self.allSeries).shown == [.loop, .garmin])
    }

    @Test func lastLineCannotBeTurnedOff() {
        let onlyLoop = PredictionSeriesSelection(shown: [.loop, .races])
        #expect(onlyLoop.toggling(.loop, available: Self.allSeries) == onlyLoop)
        #expect(onlyLoop.toggling(.races, available: Self.allSeries).shown == [.loop])
        let onlyLastYear = PredictionSeriesSelection(shown: [.loopLastYear])
        #expect(onlyLastYear.toggling(.loopLastYear, available: Self.allSeries) == onlyLastYear)
    }

    @Test func lineWithoutDataDoesNotCountAsRemaining() {
        let selection = PredictionSeriesSelection.standard
        #expect(selection.toggling(.loop, available: [.loop, .loopLastYear, .races]) == selection)
        #expect(selection.toggling(.loop, available: Self.allSeries).shown == [.garmin, .races])
    }

    @Test func selectionWithoutDrawableLineFallsBackToStandard() {
        var chart = Self.chart()
        chart.garmin = []
        let available = Set(PredictionSeriesSelection.available(in: chart))
        let saved = PredictionSeriesSelection(shown: [.garmin, .races])

        let drawable = saved.drawable(available: available)
        #expect(drawable == .standard)
        #expect(!drawable.chart(chart).average.isEmpty)
        #expect(saved.stored == "garmin,races")
        #expect(PredictionSeriesSelection(shown: [.loop]).drawable(available: available).shown == [.loop])
    }

    @Test func topCardFollowsSelection() {
        let values = GarminLastYearValues(loop: "43:10", garmin: "42:50")
        let standard = PredictionSeriesSelection.standard
        #expect(standard.showsTodayComparison)
        #expect(standard.lastYear(values) == nil)
        #expect(standard.lastYearLine("Há 1 ano: 43:10", comparesGarmin: true) == nil)
        #expect(standard.lastYearLine("Há 1 ano: 43:10", comparesGarmin: false) == "Há 1 ano: 43:10")

        let withoutGarmin = PredictionSeriesSelection(shown: [.loop, .loopLastYear])
        #expect(!withoutGarmin.showsTodayComparison)
        #expect(withoutGarmin.lastYear(values) == GarminLastYearValues(loop: "43:10", garmin: nil))
        #expect(withoutGarmin.lastYearLine("Há 1 ano: 43:10", comparesGarmin: true) == "Há 1 ano: 43:10")

        let both = PredictionSeriesSelection(shown: [.loop, .loopLastYear, .garminLastYear])
        #expect(both.lastYear(values) == values)
        #expect(both.lastYear(GarminLastYearValues(loop: nil, garmin: "42:50")) == GarminLastYearValues(loop: nil, garmin: "42:50"))
    }

    @Test func chartDropsHiddenSeriesAndSelectionFollows() {
        let chart = Self.chart()
        #expect(PredictionSeriesSelection.available(in: chart) == PredictionSeries.allCases)

        let standard = PredictionSeriesSelection.standard.chart(chart)
        #expect(standard.lastYear.isEmpty)
        #expect(standard.garminLastYear.isEmpty)
        #expect(!standard.average.isEmpty && !standard.garmin.isEmpty && !standard.markers.isEmpty)
        let selection = standard.selection(at: Self.today.chartDate)
        #expect(selection?.loopLastYear == nil && selection?.garminLastYear == nil)
        #expect(selection?.loop != nil && selection?.garmin != nil)

        let lastYearOnly = PredictionSeriesSelection(shown: [.loopLastYear]).chart(chart)
        #expect(lastYearOnly.average.isEmpty && lastYearOnly.garmin.isEmpty && lastYearOnly.markers.isEmpty)
        let lastYearSelection = lastYearOnly.selection(at: Self.today.chartDate)
        #expect(lastYearSelection?.loopLastYear != nil)
        #expect(lastYearSelection?.loop == nil && lastYearSelection?.garmin == nil && lastYearSelection?.garminLastYear == nil)
    }

    @MainActor @Test func togglesAndChartRender() throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let chart = Self.chart()
        let all = PredictionSeriesSelection.available(in: chart)
        for (name, selection) in [
            ("prediction-series-standard", PredictionSeriesSelection.standard),
            ("prediction-series-garmin-off", PredictionSeriesSelection(shown: [.loop, .loopLastYear])),
        ] {
            let view = VStack(alignment: .leading, spacing: 8) {
                DSFlowLayout(spacing: 0) {
                    ForEach(all, id: \.self) { series in
                        PredictionSeriesToggle(series: series, isOn: selection.contains(series)) {}
                    }
                }
                MetricChart(data: selection.chart(chart), style: .full)
            }
            .padding(16)
            .frame(width: 400)
            .background(BrandColors.card)
            .environment(\.colorScheme, .dark)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            try image.pngData()?.write(to: URL(filePath: dir).appending(path: "\(name).png"))
        }
    }

    private static let today = Day(year: 2026, month: 11, day: 18)

    private static func chart() -> MetricChartData {
        let days = (0..<180).map { today.adding(days: -$0) }.reversed()
        func points(_ base: Double, _ slope: Double, wave: Double) -> [ChartPoint] {
            days.enumerated().map { index, day in ChartPoint(date: day.chartDate, value: base - slope * Double(index) + wave * sin(Double(index) / 9)) }
        }
        return MetricChartData(
            kind: .prediction10k, daily: [], average: points(2_560, 0.6, wave: 6), lastYear: points(2_660, 0.4, wave: 8),
            projection: [], projectionBand: [], normalBand: nil,
            markers: [MetricChartMarker(date: today.adding(days: -100).chartDate, name: "Prova teste")],
            raceDayPoint: nil, todayDate: today.chartDate,
            comparesGarmin: true, garmin: points(2_530, 0.55, wave: 10), garminLastYear: points(2_620, 0.3, wave: 5)
        )
    }
}
