import Foundation
import LoopCore
import Metrics
import Testing
@testable import loop

@Suite struct EvolutionForecastTests {
    private typealias T = EvolutionForecastText
    private static let start = Day(iso: "2026-01-01")!

    private static func distance(
        _ meters: Double, isRace: Bool = false, values: [Double] = [3_000], target: Double? = nil, record: Double? = nil
    ) -> EvolutionDistance {
        EvolutionDistance(
            meters: meters, label: "", isRace: isRace, caption: "", today: values.last ?? 0, change: nil, target: target, record: record,
            points: values.enumerated().map { ChartPoint(date: start.adding(days: $0).chartDate, value: $1) }, events: []
        )
    }

    @Test func changeWithinTheMarginIsStable() throws {
        let stable = try #require(EvolutionSummaryText.predictionChange(-15, today: 2_985))
        #expect(stable.text == "estável")
        #expect(stable.trend == .same)
        let faster = try #require(EvolutionSummaryText.predictionChange(-16, today: 2_984))
        #expect(faster.text == "16\u{00A0}s mais rápida")
        #expect(faster.trend == .better)
        let slower = try #require(EvolutionSummaryText.predictionChange(96, today: 3_096))
        #expect(slower.text == "1min36 mais lenta")
        #expect(slower.trend == .worse)
        #expect(EvolutionSummaryText.predictionChange(nil, today: 3_000) == nil)
    }

    @Test func recordShowsTheGap() {
        #expect(T.record(today: 2_988, record: 3_000) == ("★ 12\u{00A0}s abaixo do RP", true))
        #expect(T.record(today: 3_015, record: 3_000) == ("15\u{00A0}s acima do RP", false))
        #expect(T.record(today: 3_000.2, record: 3_000) == ("igual ao RP", false))
        #expect(T.record(today: 3_000, record: nil) == ("sem RP ainda", false))
        #expect(T.goal(today: 1_212, target: 1_200) == "alvo 20:00 · faltam 12\u{00A0}s")
    }

    @Test func balloonShowsTheDayAndTheForecast() {
        let point = ChartPoint(date: Self.start.chartDate, value: 3_000)
        #expect(T.day(point) == "1 jan 2026")
        #expect(T.spoken(point) == "1 jan 2026, previsão de 50:00")
    }

    @Test func onlyAHorizontalDragMovesTheBalloon() {
        #expect(HorizontalDragCoordinator.isHorizontal(CGPoint(x: -200, y: 40)))
        #expect(!HorizontalDragCoordinator.isHorizontal(CGPoint(x: 40, y: -200)))
    }

    @Test func lineGoesThroughTheStartTheEventsAndToday() {
        let points = [3_000, 3_000.2, 2_990, 2_990.1, 2_990.2].enumerated().map { (Self.start.adding(days: $0), $1) }
        let event = PredictionEvent(day: Self.start.adding(days: 2), seconds: 2_990, change: -10.2, kind: .threshold)
        let line = EvolutionForecastSeries.line(points, events: [event])
        #expect(line.map(\.value) == [3_000, 2_990, 2_990.2])
        #expect(line.map(\.date) == [0, 2, 4].map { Self.start.adding(days: $0).chartDate })
        #expect(EvolutionForecastSeries.line([], events: []).isEmpty)
        #expect(EvolutionForecastSeries.line(Array(points.prefix(1)), events: []).count == 1)
    }

    @Test func curveNeverPassesTheValuesItConnects() {
        let points = [CGPoint(x: 0, y: 10), CGPoint(x: 30, y: 40), CGPoint(x: 40, y: 12), CGPoint(x: 90, y: 12), CGPoint(x: 100, y: 30)]
        let bounds = EvolutionForecastSeries.curve(points).boundingRect
        #expect(abs(bounds.minY - 10) < 0.01 && abs(bounds.maxY - 40) < 0.01)
        #expect(EvolutionForecastSeries.curve([]).isEmpty)
    }

    @Test func scaleNeverMagnifiesASmallChange() {
        let flat = EvolutionForecastSeries.scale(Self.distance(10_000, values: [3_001, 3_000]), includesRules: true)
        #expect(abs(flat.domain.upperBound - flat.domain.lowerBound - 48) < 0.001)
        #expect(flat.marks.allSatisfy { flat.domain.contains($0) && $0.truncatingRemainder(dividingBy: 10) == 0 })
        #expect((2...6).contains(flat.marks.count))

        let distance = Self.distance(10_000, values: [3_100, 3_000], target: 2_900)
        #expect(EvolutionForecastSeries.scale(distance, includesRules: true).domain.contains(2_900))
        #expect(!EvolutionForecastSeries.scale(distance, includesRules: false).domain.contains(2_900))
    }

    @Test func ruleLabelStaysInsideTheChart() {
        #expect(EvolutionForecastSeries.rule(3_000, in: 2_900...3_100).isBelow)
        #expect(!EvolutionForecastSeries.rule(3_090, in: 2_900...3_100).isBelow)
    }

    @Test func tapPicksTheNearestPoint() {
        let points = [0, 10, 30].map { ChartPoint(date: Self.start.adding(days: $0).chartDate, value: 3_000) }
        #expect(EvolutionForecastSeries.nearest(points, to: Self.start.adding(days: 14).chartDate) == 1)
        #expect(EvolutionForecastSeries.nearest([], to: .now) == nil)
    }

    @Test func raceTakesTheWholeRow() {
        let distances = [Self.distance(15_000, isRace: true)] + [5_000, 10_000, 21_097.5].map { Self.distance($0) }
        #expect(EvolutionDistances.rows(distances, columns: 2).map { $0.map(\.meters) } == [[15_000], [5_000, 10_000], [21_097.5]])
        #expect(EvolutionDistances.rows(distances, columns: 1).count == 4)
    }
}
