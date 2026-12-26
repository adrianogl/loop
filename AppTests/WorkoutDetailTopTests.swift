import FITReader
import LoopCore
import SwiftUI
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct WorkoutDetailTopTests {
    private static func block(_ label: String, status: BlockStatus, kind: BlockKind = .active, target: StepTarget? = nil, speed: Double = 4) -> WorkoutBlock {
        let step = target.map { PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 1_000), target: $0) }
        return WorkoutBlock(
            kind: kind, ordinal: 1, label: label, prescribed: step, laps: [], seconds: 1_000 / speed, distance: 1_000, avgSpeed: speed,
            avgHeartRate: nil, maxHeartRate: nil, dominantZone: nil, status: status
        )
    }

    private static let summary = WorkoutSummary(
        title: "Limiar 9 km", dateText: "", distanceText: "9,1", durationText: "40:11", paceText: "4:25/km", averageHeartRateText: "158",
        elevationText: "+8 m", loadText: "221", hasPrescription: true, bestKilometerText: "4:02", maxHeartRateText: "173",
        loadCaption: "carga média", place: "Belo Horizonte", timeText: "20:19", kind: "Corrida livre"
    )

    @Test func resultCountsTheBlocksOnTarget() {
        let hit = Self.block("Bloco 1", status: .inTarget)
        let miss = Self.block("Bloco 2", status: .slower)
        #expect(SummaryHeaderText.blocksResult([hit, hit, hit]) == "Os três blocos no alvo.")
        #expect(SummaryHeaderText.blocksResult([hit, miss, hit]) == "2 de 3 blocos no alvo.")
        #expect(SummaryHeaderText.blocksResult([miss, miss]) == "Nenhum dos dois blocos no alvo.")
        #expect(SummaryHeaderText.blocksResult([hit]) == nil)
        #expect(SummaryHeaderText.blocksResult([hit, Self.block("Trote", status: .inTarget, kind: .recovery)]) == nil)
    }

    @Test func resultForgivesUpToThreePercentFaster() {
        let hit = Self.block("Tiro 1", status: .inTarget)
        let target = SyntheticRun.pace(200, 210)
        let slightly = Self.block("Tiro 2", status: .faster, target: target, speed: 1_000 / 195)
        let tooFast = Self.block("Tiro 3", status: .faster, target: target, speed: 1_000 / 190)
        #expect(SummaryHeaderText.blocksResult([hit, slightly]) == "Os dois tiros no alvo.")
        #expect(SummaryHeaderText.blocksResult([hit, slightly, tooFast]) == "2 de 3 tiros no alvo.")
    }

    @Test func numbersFollowTheOrderOfTheMock() {
        let items = SummaryHeaderText.numbers(Self.summary, plannedMeters: 9_000)
        #expect(items.map(\.value) == ["9,1 km", "40:11", "4:25", "4:02", "158", "173", "+8 m", "221"])
        #expect(items.map(\.caption) == ["de 9 km", "tempo", "pace", "melhor km", "FC média", "FC máx", "desnível", "carga Garmin"])
        #expect(SummaryHeaderText.numbers(Self.summary, plannedMeters: nil).first?.caption == "distância")
    }

    @Test func readinessTakesThePlaceOfTheLoadShownInTheTable() {
        let items = SummaryHeaderText.numbers(Self.summary, plannedMeters: 9_000, showsLoad: false, readiness: 72)
        #expect(items.count == 8)
        #expect(items.last?.value == "72")
        #expect(items.last?.caption == "prontidão no dia")
        #expect(SummaryHeaderText.numbers(Self.summary, plannedMeters: 9_000, showsLoad: false).last?.caption == "desnível")
    }

    @Test func contextJoinsWeatherPlaceAndLoadLevel() {
        let weather = RunWeather(temperature: 25, dewPoint: 22)
        #expect(SummaryHeaderText.context(Self.summary, weather: weather, name: nil, isInPlan: true)
            == "25 °C, dia abafado (orvalho 22 °C). Belo Horizonte, 20:19. Carga Garmin média.")
        #expect(SummaryHeaderText.context(Self.summary, weather: nil, name: nil) == "Belo Horizonte, 20:19, corrida livre. Carga Garmin média.")
    }

    @Test func stopsShowTheTotalTheReasonAndTheHiddenOnes() {
        let stops = [
            WorkoutStop(number: 1, startMeters: 3_020, seconds: 55, reason: .habitual),
            WorkoutStop(number: 2, startMeters: 5_010, seconds: 85, reason: .plannedRest),
            WorkoutStop(number: 3, startMeters: 7_000, seconds: 155, reason: .plannedRest),
        ]
        #expect(RouteStopsText.summary(stops) == "3 paradas, 4:55")
        #expect(RouteStopsText.summary([stops[0]]) == "1 parada, 0:55")
        #expect(RouteStopsText.summary([]) == nil)
        #expect(RouteStopsText.summary(RouteStopsText.unplanned(stops)) == "1 parada, 0:55")
        #expect(RouteStopsText.rests(stops).map(\.number) == [2, 3])
        #expect(RouteStopsText.restTitle(RouteStopsText.rests(stops)) == "2 descansos do treino")
        #expect(RouteStopsText.restTitle([stops[1]]) == "1 descanso do treino")
        #expect(RouteStopsText.total(RouteStopsText.rests(stops)) == "4:00")
        #expect(RouteStopsText.unplannedText([]) == "nenhuma parada fora do plano")
        #expect(RouteStopsText.unplannedText([stops[0]]) == "1 parada fora do plano")
        #expect(RouteStopsText.kilometer(stops[0]) == "km 3,0")
        #expect(stops.map(RouteStopsText.reason) == ["lugar onde você costuma parar", "descanso do treino", "descanso do treino"])
        #expect(RouteStopsText.more(3) == "Ver mais 3 paradas")
        #expect(RouteStopsText.pinLabels([stops[0], stops[2]]) == ["1", "· 3"])
    }

    @Test func doneTitleUsesTheMetersThatWereRun() {
        #expect(SummaryHeaderText.doneTitle("VO2 9 km", meters: 10_500, hasPrescription: true) == "VO2 máx 10,5 km")
        #expect(SummaryHeaderText.doneTitle("VO2 12x400", meters: 10_500, hasPrescription: true) == "VO2 máx 10,5 km")
        #expect(SummaryHeaderText.doneTitle("Rodagem 10 km", meters: 10_000, hasPrescription: true) == "Rodagem 10 km")
        #expect(SummaryHeaderText.doneTitle("Rodagem", meters: 8_000, hasPrescription: true) == "Rodagem 8 km")
        #expect(SummaryHeaderText.doneTitle("Corrida", meters: 8_000, hasPrescription: false) == "Corrida")
        #expect(SummaryHeaderText.doneTitle("Corrida 10/03", meters: 8_000, hasPrescription: true) == "Corrida 10/03")
    }
}
