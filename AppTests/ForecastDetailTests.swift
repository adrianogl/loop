import Foundation
import Insights
import LoopCore
import Metrics
import Storage
import SwiftData
import Testing
@testable import loop

@MainActor
@Suite struct ForecastDetailTests {
    private typealias T = ForecastDetailText
    private static let today = Day(iso: WorkoutDetailFixtures.day(WorkoutDetailFixtures.base))!

    private static func source(distance: Double, label: String, goalSeconds: Double? = nil, raceDay: Day?, records: [PersonalRecord] = []) -> EvolutionDistanceSource {
        EvolutionDistanceSource(
            outlook: RaceOutlook(distance: distance, label: label, today: 3_700, yearAgo: nil, series: [], goalSeconds: goalSeconds, assessment: nil),
            raceDay: raceDay, racePoints: [], cards: [:], goals: [], records: records, today: today
        )
    }

    @Test func sentenceComparesWithTheStartOfThePeriod() {
        let faster = T.sentence(today: 3_710, change: -23, period: .sixMonths)
        #expect(faster.primary == "23\u{00A0}s mais rápida.")
        #expect(faster.secondary == "Há 6 meses, era 1:02:13.")
        let stable = T.sentence(today: 3_710, change: 4, period: .plan)
        #expect(stable.primary == "Estável.")
        #expect(stable.secondary == "No início do plano, era 1:01:46.")
        #expect(T.sentence(today: 3_710, change: nil, period: .all).primary == "Sem comparação no período.")
        #expect(T.sentence(today: nil, change: nil, period: .all).primary == "Sem dados suficientes.")
    }

    @Test func lanesShowTargetAndRecord() {
        let full = T.lanes(today: 2_414, change: -15, reference: ForecastReference(target: 2_400, record: 2_433), tracksRecord: true)
        #expect(full == [
            ForecastLane(title: "Hoje", value: "40:14", style: .number),
            ForecastLane(title: "Mudança", value: "15\u{00A0}s mais rápida", style: .phrase),
            ForecastLane(title: "Alvo 40:00", value: "faltam 14\u{00A0}s", style: .phrase),
            ForecastLane(title: "Recorde 40:33", value: "19\u{00A0}s abaixo", style: .record),
        ])
        let race = T.lanes(today: 3_710, change: nil, reference: ForecastReference(), tracksRecord: false)
        #expect(race.map(\.title) == ["Hoje", "Alvo"])
        #expect(race.last == ForecastLane(title: "Alvo", value: "sem alvo", style: .missing))
        #expect(T.lanes(today: 2_414, change: nil, reference: ForecastReference(record: 2_400), tracksRecord: true).last?.value == "14\u{00A0}s acima")
    }

    @Test func pageKnowsTheRaceOnlyInItsDistance() {
        let day = Self.today.adding(days: 97)
        let race = Self.source(distance: 15_000, label: "15 km", goalSeconds: 3_600, raceDay: day)
        let own = EvolutionDistances.reference(meters: 15_000, source: race)
        #expect(own.isRace && own.target == 3_600)
        #expect(own.caption?.hasSuffix("97 dias") == true)
        #expect(EvolutionDistances.reference(meters: 10_000, source: race) == ForecastReference())

        let record = PersonalRecord(label: "10 km", seconds: 2_433, date: Self.today.chartDate, source: "", meters: 10_000)
        let standard = EvolutionDistances.reference(meters: 10_000, source: Self.source(distance: 10_000, label: "10 km", raceDay: day, records: [record]))
        #expect(standard.isRace && standard.record == 2_433)

        let removed = EvolutionDistances.reference(meters: 15_000, source: Self.source(distance: 10_000, label: "10 km", raceDay: nil))
        #expect(removed == ForecastReference())
    }

    @Test func chartIncludesTargetRecordAndRaces() {
        let start = Day(iso: "2026-01-01")!
        let history = (0..<100).map { (start.adding(days: $0), 3_000 - Double($0) / 10) }
        let event = PredictionEvent(day: start.adding(days: 40), seconds: 2_996, change: -3, kind: .race)
        let chart = ForecastChartData.make(
            label: "10 km", today: 2_990.1, history: history, events: [event],
            raceDays: [start.adding(days: -5), start.adding(days: 40), start.adding(days: 43), start.adding(days: 80), start.adding(days: 200)]
        )
        #expect(chart.races.map(\.date) == [40, 43, 80].map { start.adding(days: $0).chartDate })
        #expect(chart.races.first?.value == 2_996)
        #expect(chart.races.allSatisfy { race in chart.loop.contains { $0.date == race.date && $0.value == race.value } })
        #expect(chart.labelledRaces == Set([40, 80].map { start.adding(days: $0).chartDate }))
        let domain = chart.scale(reference: ForecastReference(target: 2_900, record: 3_100)).domain
        #expect(domain.contains(2_900) && domain.contains(3_100))
        #expect(!chart.scale(reference: ForecastReference()).domain.contains(2_900))
    }

    @Test func racePageLoadsAndSwitchesPeriod() async throws {
        let model = RaceForecastModel(meters: 15_000, period: .sixMonths, planStart: Self.today.adding(days: -10), container: try EvolutionModelTests.store(), today: Self.today)
        #expect(model.label == "15 km")
        #expect(!model.isLoaded)
        await model.load()
        let chart = try #require(model.chart)
        #expect(chart.loop.last?.date == Self.today.chartDate)
        #expect(chart.garmin.isEmpty)
        let selection = Task { await model.select(period: .plan) }
        while model.period != .plan { await Task.yield() }
        if model.isLoading { #expect(model.loadedPeriod == .sixMonths) }
        await selection.value
        #expect(model.period == .plan && model.loadedPeriod == .plan && !model.isLoading)
        let plan = try #require(model.chart)
        #expect(plan.today == chart.today)
        #expect(plan.loop.first?.date == Self.today.adding(days: -10).chartDate)
        #expect(plan.loop.first?.date != chart.loop.first?.date)
    }

    @Test func racePageWithoutDataStillAnswers() async throws {
        let model = RaceForecastModel(meters: 15_000, period: .plan, planStart: nil, container: try TrainingSchema.container(inMemory: true), today: Self.today)
        await model.load()
        #expect(model.period == EvolutionConstants.defaultPeriod)
        #expect(model.isLoaded && !model.isLoading)
        #expect(model.chart == nil)
        #expect(T.sentence(today: model.chart?.today, change: model.change, period: model.period).secondary?.isEmpty == false)
    }

    @Test func predictionPageHasTheForecastAndTheOthersDoNot() async throws {
        let container = try EvolutionModelTests.store()
        let prediction = MetricDetailModel(kind: .prediction10k, period: .sixMonths, container: container, today: Self.today)
        await prediction.load()
        #expect(prediction.forecast?.today == prediction.stats?.current)
        #expect(prediction.statCells.map(\.title) == ["Média", "Mínimo", "Máximo"])
        let heart = MetricDetailModel(kind: .restingHeartRate, period: .sixMonths, container: container, today: Self.today)
        await heart.load()
        #expect(heart.forecast == nil)
        #expect(heart.statCells.count == 4)
    }
}
