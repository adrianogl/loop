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
            points: EvolutionForecastSeries.steps(values.enumerated().map { (start.adding(days: $0), $1) }), events: []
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

    @Test func eventNamesTheWorkout() {
        func name(_ kind: EffortKind?, _ kilometers: Double?) -> String {
            T.name(PredictionEvent(day: Self.start, seconds: 3_000, change: 10, kind: kind, kilometers: kilometers))
        }
        #expect(name(.threshold, 9.24) == "Limiar 9,2 km")
        #expect(name(.interval, 8.02) == "VO2 8 km")
        #expect(name(.split5k, 12) == "Corrida de 12 km")
        #expect(name(.race, 10.13) == "Prova de 10 km")
        #expect(name(.race, 21.24) == "Prova de 21,1 km")
        #expect(name(.race, 42.5) == "Prova de 42,2 km")
        #expect(name(.threshold, nil) == "Limiar")
        #expect(name(nil, nil) == "Resultado antigo saiu da conta")
    }

    @Test func voiceOverReadsTheWholeEvent() {
        let event = PredictionEvent(day: Self.start, seconds: 3_000, change: -55, kind: .threshold, kilometers: 9)
        #expect(T.spoken(event) == "Limiar 9 km, 1 jan 2026, 50:00, 55\u{00A0}s mais rápida")
    }

    @Test func stepsDropOnlyDaysWithTheSameTime() {
        let points = [3_000, 3_000.2, 2_990, 2_990.1, 2_990.2].enumerated().map { (Self.start.adding(days: $0), $1) }
        let steps = EvolutionForecastSeries.steps(points)
        #expect(steps.map(\.value) == [3_000, 2_990, 2_990.2])
        #expect(steps.last?.date == Self.start.adding(days: 4).chartDate)
        #expect(EvolutionForecastSeries.steps([]).isEmpty)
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

    @Test func closeRulesDoNotShareTheSameSide() {
        #expect(EvolutionForecastSeries.rule(3_000, avoiding: 3_005, in: 2_900...3_100).isTrailing)
        #expect(!EvolutionForecastSeries.rule(3_000, avoiding: 3_050, in: 2_900...3_100).isTrailing)
        #expect(!EvolutionForecastSeries.rule(3_090, avoiding: nil, in: 2_900...3_100).isBelow)
    }

    @Test func tapPicksTheNearestEvent() {
        let events = [0, 10, 30].map { PredictionEvent(day: Self.start.adding(days: $0), seconds: 3_000, change: 5, kind: nil) }
        #expect(EvolutionForecastSeries.nearest(events, to: Self.start.adding(days: 14).chartDate) == 1)
        #expect(EvolutionForecastSeries.nearest([], to: .now) == nil)
    }

    @Test func raceTakesTheWholeRow() {
        let distances = [Self.distance(15_000, isRace: true)] + [5_000, 10_000, 21_097.5].map { Self.distance($0) }
        #expect(EvolutionDistances.rows(distances, columns: 2).map { $0.map(\.meters) } == [[15_000], [5_000, 10_000], [21_097.5]])
        #expect(EvolutionDistances.rows(distances, columns: 1).count == 4)
    }
}
