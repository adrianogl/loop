import Foundation
import LoopCore
import Metrics
import Testing
@testable import loop

@Suite struct EvolutionForecastTests {
    private typealias T = EvolutionForecastText
    private static let start = Day(iso: "2026-01-01")!

    private static func distance(
        _ meters: Double, isRace: Bool = false, values: [Double] = [3_000], change: Double? = nil, reference: ForecastReference = ForecastReference()
    ) -> EvolutionDistance {
        EvolutionDistance(
            meters: meters, label: EvolutionDistances.label(meters: meters), isRace: isRace, today: values.last ?? 0, change: change, reference: reference,
            points: values.enumerated().map { ChartPoint(date: start.adding(days: $0).chartDate, value: $1) }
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
        let day = Self.start.chartDate
        let loop = ForecastSelection(date: day, loop: 3_000, garmin: nil, loopLastYear: nil, garminLastYear: nil)
        #expect(T.balloon(loop) == [ForecastBalloonColumn(title: "1 jan 2026", value: "50:00", isMain: true)])
        #expect(T.spoken(loop) == "1 jan 2026, previsão de 50:00")
        let compared = ForecastSelection(date: day, loop: 3_000, garmin: 2_980, loopLastYear: 3_100, garminLastYear: nil)
        #expect(T.balloon(compared).map(\.value) == ["50:00", "49:40", "51:40"])
        #expect(T.spoken(compared) == "1 jan 2026, previsão de 50:00, Garmin 20 s mais rápida 49:40, há 1 ano 51:40")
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
        let flat = EvolutionForecastSeries.scale(values: [3_001, 3_000], today: 3_000)
        #expect(abs(flat.domain.upperBound - flat.domain.lowerBound - 48) < 0.001)
        #expect(flat.marks.allSatisfy { flat.domain.contains($0) && $0.truncatingRemainder(dividingBy: 10) == 0 })
        #expect((2...6).contains(flat.marks.count))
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
        let blocks = EvolutionBlocks.forecast([Self.distance(15_000, isRace: true)] + [5_000, 10_000, 21_097.5].map { Self.distance($0) })
        #expect(EvolutionBlocks.rows(blocks, columns: 2).map { $0.map(\.label) } == [["15 km"], ["5 km", "10 km"], ["21,1 km"]])
        #expect(EvolutionBlocks.rows(blocks, columns: 1).count == 4)
    }

    @Test func everyDistanceOpensItsOwnPage() {
        #expect(EvolutionDistances.route(meters: 15_000) == .raceForecast(15_000))
        #expect(EvolutionDistances.route(meters: 10_100) == .raceForecast(10_100))
        #expect(EvolutionDistances.route(meters: 10_000) == .metric(.prediction10k))
        #expect(EvolutionDistances.route(meters: 21_100) == .metric(.predictionHalf))
        #expect(EvolutionDistances.route(meters: 3_000) == .metric(.prediction3k))
        #expect(EvolutionDistances.label(meters: 15_000) == "15 km")
        #expect(EvolutionDistances.label(meters: 10_100) == "10,1 km")
        #expect(EvolutionDistances.label(meters: 21_100) == "21,1 km")
    }

    @Test func blockIsSpokenAsOneSentence() throws {
        let race = try #require(EvolutionBlocks.forecast([Self.distance(
            15_000, isRace: true, change: -22, reference: ForecastReference(isRace: true, caption: "Prova em 4 de abril · 97 dias", target: 2_970)
        )]).first)
        #expect(EvolutionBlocks.spoken(race) == "15 km, Prova em 4 de abril · 97 dias, 50:00, melhorou, 22\u{00A0}s mais rápida, alvo 49:30, faltam 30\u{00A0}s")
        let other = try #require(EvolutionBlocks.forecast([Self.distance(10_000, change: 1, reference: ForecastReference(caption: "Meta sem data", target: 2_970, record: 3_010))]).first)
        #expect(other.caption == nil)
        #expect(EvolutionBlocks.spoken(other) == "10 km, 50:00, estável, ★ 10\u{00A0}s abaixo do RP, alvo 49:30 · faltam 30\u{00A0}s")
    }

    @Test func sparklineDrawsUpForBetterAndSkipsRepeatedDays() {
        let points = [(0, 10.0), (5, 12), (5, 20), (10, 15)].map { ChartPoint(date: Self.start.adding(days: $0.0).chartDate, value: $0.1) }
        let size = CGSize(width: 104, height: 28)
        let higher = EvolutionForecastSeries.positions(EvolutionSparklineData(points: points, domain: 10...20, lowerIsBetter: false), in: size)
        #expect(higher.count == 3)
        #expect(higher.map(\.y) == [24, 4, 14])
        let lower = EvolutionForecastSeries.positions(EvolutionSparklineData(points: points, domain: 10...20, lowerIsBetter: true), in: size)
        #expect(lower.map(\.y) == [4, 24, 14])
        #expect(EvolutionForecastSeries.positions(EvolutionSparklineData(points: [], domain: nil, lowerIsBetter: true), in: size).isEmpty)
    }
}
