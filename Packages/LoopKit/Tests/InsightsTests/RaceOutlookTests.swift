import Foundation
import Metrics
import Storage
import SwiftData
import Testing
import LoopCore
@testable import Insights

@Suite struct RaceOutlookTests {
    @Test func raceOutlookUsesTodayPrediction() throws {
        var models: [any PersistentModel] = improvingRuns()
        models.append(race(name: "Prova", inDays: 30, goal: 1_450))
        let context = try makeContext(models)

        let outlook = try raceOutlook(context: context, today: fixtureToday)

        #expect(outlook.goalSeconds == 1_450)
        #expect(outlook.assessment == .challenging)
        #expect(abs((outlook.today ?? 0) - 1_500) < 1e-6)
        #expect(outlook.series.last?.0 == fixtureToday)
    }

    @Test func raceOutlookEasyGoal() throws {
        var models: [any PersistentModel] = improvingRuns()
        models.append(race(name: "Prova", inDays: 30, goal: 1_550))
        let context = try makeContext(models)

        let outlook = try raceOutlook(context: context, today: fixtureToday)

        #expect(outlook.assessment == .easy)
    }

    @Test func raceOutlookAggressiveGoal() throws {
        var models: [any PersistentModel] = improvingRuns(todaySplit: 1_500, slopePerDay: -2)
        models.append(race(name: "Prova", inDays: 30, goal: 1_100))
        let context = try makeContext(models)

        let outlook = try raceOutlook(context: context, today: fixtureToday)

        #expect(outlook.assessment == .aggressive)
    }

    @Test func raceOutlookWithoutRaceUsesHalf() throws {
        let context = try makeContext(improvingRuns(over: 400))

        let outlook = try raceOutlook(context: context, today: fixtureToday)

        #expect(outlook.distance == 21_097.5)
        #expect(outlook.label == "21,1 km")
        #expect(outlook.goalSeconds == nil)
        #expect(outlook.assessment == nil)
        #expect(abs((outlook.today ?? 0) - riegel(seconds: 1_500, from: 5_000, to: 21_097.5)) < 1e-6)
        #expect(abs((outlook.yearAgo ?? 0) - riegel(seconds: 1_500 + 2 * 366, from: 5_000, to: 21_097.5)) < 1e-6)
    }

    @Test func racePredictionSeriesCoversPeriodUntilToday() throws {
        let context = try makeContext(improvingRuns(over: 400))
        let planStart = fixtureToday.adding(days: -40)

        let history = try racePredictionHistory(distance: 5_000, context: context, today: fixtureToday, period: .plan, planStart: planStart)
        let outlook = raceOutlook(
            distance: 5_000, goalSeconds: nil, efforts: try raceEfforts(context: context, today: fixtureToday), today: fixtureToday
        )

        let series = history.points
        #expect(series.first?.0 == planStart)
        #expect(series.last?.0 == fixtureToday)
        #expect(series.last?.1 == outlook.today)
        #expect(!history.events.isEmpty)
        #expect(history.events.allSatisfy { $0.day > planStart && $0.kind != nil && $0.kilometers == 10 })
    }

    @Test func chunkedSeriesMatchesPredictionSeries() {
        let efforts = (0..<200).map { index in
            Effort(
                distance: index.isMultiple(of: 3) ? 1_000 : 5_000,
                seconds: index.isMultiple(of: 3) ? 280 + Double(index % 11) : 1_450 + Double(index % 37) * 7,
                day: daysAgo(index * 2),
                kind: index.isMultiple(of: 3) ? .split1k : .split5k
            )
        }

        let chunked = chunkedPredictionSeries(distance: 10_000, efforts: efforts, from: daysAgo(365), to: fixtureToday)
        let plain = predictionSeries(distance: 10_000, efforts: efforts, from: daysAgo(365), to: fixtureToday)

        #expect(chunked.map(\.0) == plain.map(\.0))
        #expect(chunked.map(\.1) == plain.map(\.1))
    }
}
