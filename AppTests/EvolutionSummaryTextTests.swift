import Foundation
import Insights
import Testing
@testable import loop

@Suite struct EvolutionSummaryTextTests {
    private static func data(_ kinds: [MetricKind]) -> [MetricKind: MetricCardData] {
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        var data: [MetricKind: MetricCardData] = [:]
        for kind in kinds {
            let chart = MetricChartData(kind: kind, daily: [], average: [], lastYear: [], projection: [], projectionBand: [], normalBand: nil, markers: [], raceDayPoint: nil, todayDate: start)
            data[kind] = MetricCardData(kind: kind, stats: MetricStats(current: 1_200, average: 1_200, minimum: 1_200, maximum: 1_200, change: -10), chart: chart, garmin: nil)
        }
        return data
    }

    @Test func predictionsLeaveOutTheGoalDistance() {
        let data = Self.data([.prediction5k, .prediction10k, .predictionHalf, .predictionFull])
        #expect(EvolutionSummaryText.predictionKinds(data: data, goalKm: 21.0975) == [.prediction5k, .prediction10k, .predictionFull])
        #expect(EvolutionSummaryText.predictionKinds(data: data, goalKm: nil) == [.prediction5k, .prediction10k, .predictionHalf, .predictionFull])
    }

    @Test func predictionsSkipKindsWithoutValue() {
        let data = Self.data([.prediction10k])
        #expect(EvolutionSummaryText.predictionKinds(data: data, goalKm: nil) == [.prediction10k])
    }

    @Test func headlineEndsWithPeriod() {
        #expect(EvolutionSummaryText.headlinePrimary("Você está melhorando") == "Você está melhorando.")
        #expect(EvolutionSummaryText.headlinePrimary("Estável.") == "Estável.")
    }

    @Test func strengthValueUsesCommaDecimal() {
        #expect(EvolutionSummaryText.strengthValue(perWeek: 2.5) == "2,5 sessões/sem")
    }

    @Test func achievementsValueIsNilWithoutBoardOrChallenge() {
        #expect(EvolutionSummaryText.achievementsValue(board: nil, challenge: nil) == nil)
    }

    @Test func evolutionRouteRoundTripsThroughCodable() throws {
        let routes: [EvolutionRoute] = [.metric(.vo2max), .running, .achievements, .strength]
        let data = try JSONEncoder().encode(routes)
        #expect(try JSONDecoder().decode([EvolutionRoute].self, from: data) == routes)
    }
}
