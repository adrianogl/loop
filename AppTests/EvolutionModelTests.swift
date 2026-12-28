import Foundation
import Insights
import Storage
import SwiftData
import Testing
import LoopCore
@testable import loop

@MainActor
@Suite struct EvolutionModelTests {
    private static let today = Day(iso: WorkoutDetailFixtures.day(WorkoutDetailFixtures.base))!

    static func store(goalSeconds: Double? = 6_300) throws -> ModelContainer {
        let container = try TodayModelTests.store(withRace: true, goalSeconds: goalSeconds)
        let context = container.mainContext
        for offset in 41...300 {
            context.insert(DailyRecord(day: today.adding(days: -offset).iso, restingHR: 50 + offset % 5, hrvLastNight: 60))
        }
        try context.save()
        return container
    }

    @Test func evolutionShowsSixIndicatorsInOrder() async throws {
        let model = EvolutionModel(container: try Self.store(), today: Self.today)
        #expect(model.isLoaded == false)
        await model.load()

        #expect(model.isLoaded)
        #expect(model.overall.indicators.map(\.kind) == [.racePrediction, .vo2max, .fitness, .zone2Pace, .thresholdPace, .monthlyVolume])
        #expect(model.indicators.count == 6)
        #expect(model.indicators.first?.name == "Previsão 21,1 km")
        #expect(!model.overallSentence.isEmpty)
        #expect(model.cards.first == .vo2max)
        #expect(Set(model.cards).isSuperset(of: [.hrv, .sleep, .restingHeartRate, .bodyBattery, .zoneDistribution]))
        #expect(model.cardData[.restingHeartRate] != nil)
        #expect(model.indicators.filter(\.windowed).map(\.kind) == [.zone2Pace, .thresholdPace])
    }

    @Test func goalGapOnlyOnPrediction() async throws {
        let model = EvolutionModel(container: try Self.store(), today: Self.today)
        await model.load()

        let withGoal = model.overall.indicators.filter { $0.goalGap != nil }.map(\.kind)
        #expect(withGoal == [.racePrediction])
        #expect(model.indicators.filter { $0.goalText != nil }.map(\.kind) == [.racePrediction])
        let prediction = try #require(model.indicators.first { $0.kind == .racePrediction })
        let source = try #require(model.overall.indicators.first { $0.kind == .racePrediction })
        #expect(prediction.lowerIsBetter)
        #expect(prediction.goal == source.today.flatMap { today in source.goalGap.map { today - $0 } })
        #expect(prediction.then == source.today.flatMap { today in source.delta.map { today - $0 } })
        #expect(model.indicators.filter(\.lowerIsBetter).map(\.kind) == [.racePrediction, .zone2Pace, .thresholdPace])
    }

    @Test func evolutionPeriodReloadsCards() async throws {
        let model = EvolutionModel(container: try Self.store(), today: Self.today)
        await model.load()
        #expect(model.period == .sixMonths)
        let sixMonthsStart = model.cardData[.restingHeartRate]?.chart.average.first?.date
        await model.select(period: .oneYear)
        let oneYearStart = model.cardData[.restingHeartRate]?.chart.average.first?.date

        #expect(model.period == .oneYear)
        #expect(model.isLoadingPeriod == false)
        #expect(oneYearStart != nil && sixMonthsStart != nil)
        #expect((oneYearStart ?? .distantFuture) < (sixMonthsStart ?? .distantPast))
    }

    @Test func planPeriodShowsOnlyWithAnActivePlan() {
        let start = Self.today.adding(days: -20)
        #expect(MetricPeriodOption.options(planStart: nil).map(\.period) == [.sixMonths, .oneYear, .twoYears, .all])
        let options = MetricPeriodOption.options(planStart: start)
        #expect(options.map(\.period) == [.plan, .sixMonths, .oneYear, .twoYears, .all])
        #expect(options.first?.title == "Plano")
        #expect(options.first?.subtitle == "desde " + GoalsChatFacts.shortDay(start))
    }

    @Test func planPeriodFallsBackWhenThePlanEnds() throws {
        let model = EvolutionModel(container: try Self.store(), today: Self.today, period: .plan)
        #expect(model.period == EvolutionConstants.defaultPeriod)
        let detail = MetricDetailModel(kind: .restingHeartRate, period: .plan, container: try Self.store(), today: Self.today)
        #expect(detail.period == EvolutionConstants.defaultPeriod)
    }

    @Test func metricDetailStartsOnThePlanStart() async throws {
        let start = Self.today.adding(days: -60)
        let model = MetricDetailModel(kind: .restingHeartRate, period: .plan, planStart: start, container: try Self.store(), today: Self.today)
        await model.load()
        let first = try #require(model.series?.points.first?.0)
        #expect(first >= start)
        #expect(model.period == .plan)
    }

    @Test func metricDetailSwitchesPeriod() async throws {
        let model = MetricDetailModel(kind: .restingHeartRate, period: .sixMonths, container: try Self.store(), today: Self.today)
        await model.load()
        let sixMonths = model.series?.points.count ?? 0
        #expect(sixMonths > 0)
        #expect(model.statCells.count == 4)

        await model.select(period: .oneYear)

        #expect(model.period == .oneYear)
        #expect((model.series?.points.count ?? 0) > sixMonths)
        #expect(model.chart?.daily.count == model.series?.points.count)
        #expect(model.isLoading == false)
    }

    @Test func emptyStoreStillLoads() async throws {
        let container = try TrainingSchema.container(inMemory: true)
        let model = EvolutionModel(container: container, today: Self.today)
        await model.load()
        #expect(model.isLoaded)
        #expect(model.indicators.allSatisfy { $0.todayText == "—" })
    }

    @Test func evenGroupsBecomeEqualPairsAndOddGroupsKeepTheFeaturedFirst() {
        let four = MetricGroup(title: "Capacidade", kinds: [.vo2max, .fitness, .hillStrength, .durability])
        let three = MetricGroup(title: "Ritmo", kinds: [.thresholdPace, .zone2Pace, .thresholdHeartRate])

        #expect(four.featured == nil)
        #expect(four.pairs == [[.vo2max, .fitness], [.hillStrength, .durability]])
        #expect(three.featured == .thresholdPace)
        #expect(three.pairs == [[.zone2Pace, .thresholdHeartRate]])
        #expect(MetricGroup(title: "Vazio", kinds: []).featured == nil)
        #expect(MetricGroup(title: "Uma", kinds: [.hrv]).pairs.isEmpty)
    }

    @Test func selectedGroupFallsBackToFirst() {
        #expect(MetricGroup.selected(EvolutionConstants.predictionsGroupTitle)?.kinds.first == .prediction1k)
        #expect(MetricGroup.selected("inexistente")?.title == EvolutionConstants.metricGroups.first?.title)
        #expect(MetricGroup.selected("x", in: []) == nil)
        #expect(Set(EvolutionConstants.metricGroups.flatMap(\.kinds)) == Set(EvolutionConstants.cardKinds))
    }

    @Test func heatmapCoversTwentySixWeeks() async throws {
        let model = EvolutionModel(container: try Self.store(), today: Self.today)
        await model.load()

        let columns = model.heatmapColumns
        #expect(columns.count == 26)
        #expect(columns.allSatisfy { $0.count == 7 })
        #expect(columns.flatMap { $0 }.contains { $0.kilometers > 0 })
    }

    @Test func pageOpensInSixMonthsAndKeepsThePlanInTheMenu() {
        #expect(MetricPeriodOption.opening == .sixMonths)
        #expect(MetricPeriodOption.options(planStart: Self.today.adding(days: -20)).first?.period == .plan)
    }

    @Test func forecastKeepsTheWorkoutsThatChangedIt() async throws {
        let model = EvolutionModel(container: try Self.store(), today: Self.today)
        await model.load()

        let distances = model.distances(goals: [])
        #expect(distances.count == 4)
        #expect(distances.allSatisfy { $0.points.last?.date == Self.today.chartDate })

        let detail = MetricDetailModel(kind: .prediction10k, period: .sixMonths, container: try Self.store(), today: Self.today)
        await detail.load()
        let event = try #require(detail.series?.events.last)
        #expect(event.kind == .split5k)
        #expect(event.kilometers == 5.9)
        #expect(detail.forecast?.loop.contains { $0.date == event.day.chartDate && $0.value == event.seconds } == true)
    }

    @Test func cardSavedWithEventsStillOpens() async throws {
        let model = EvolutionModel(container: try Self.store(), today: Self.today)
        await model.load()
        let card = try #require(model.cardData[.prediction5k])
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(card)) as? [String: Any])
        json["events"] = [["day": Self.today.iso, "seconds": 1_200, "change": -3]]
        let old = try JSONDecoder().decode(MetricCardData.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.points?.count == card.points?.count)
    }

    @Test func planPeriodRunsTheCalendarUntilTheRace() async throws {
        let start = Self.today.adding(days: -20)
        let model = EvolutionModel(container: try Self.store(), today: Self.today, period: .plan, planStart: start)
        await model.load()

        let cells = model.heatmapColumns.flatMap { $0 }
        #expect(cells.first?.day == start.weekStart)
        #expect(cells.filter(\.isRace).map(\.day) == [Self.today.adding(days: 34)])
        #expect(model.heatmapWeeks == start.weekStart.days(until: Self.today.weekStart) / 7 + 1)
        #expect(model.volume.weekly.bars.first?.start == start.weekStart)
        #expect(model.overallPeriod == .plan)
    }

    @Test func choosingAPeriodKeepsItAcrossReloads() async throws {
        let model = EvolutionModel(container: try Self.store(), today: Self.today)
        #expect(!model.hasChosenPeriod)
        await model.select(period: .oneYear)
        #expect(model.hasChosenPeriod)
        #expect(model.heatmapColumns.flatMap { $0 }.allSatisfy { !$0.isRace })
    }
}
