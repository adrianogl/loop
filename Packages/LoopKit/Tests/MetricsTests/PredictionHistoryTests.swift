import LoopCore
import Testing
@testable import Metrics

private let start = Day(year: 2026, month: 1, day: 1)

private func effort(_ kind: EffortKind, seconds: Double, day offset: Int, until: Int? = nil) -> Effort {
    let day = start.adding(days: offset)
    return Effort(distance: 10_000, seconds: seconds, day: day, kind: kind, activeFrom: day, activeUntil: until.map { start.adding(days: $0) })
}

@Suite struct PredictionHistoryTests {
    @Test func pointsMatchThePredictionSeries() {
        let efforts = [effort(.race, seconds: 3_000, day: 0), effort(.threshold, seconds: 2_880, day: 20), effort(.split5k, seconds: 2_800, day: 31)]
        let end = start.adding(days: 60)
        let history = predictionHistory(distance: 10_000, efforts: efforts, from: start, to: end)
        let series = predictionSeries(distance: 10_000, efforts: efforts, from: start, to: end)
        #expect(history.points.map(\.0) == series.map(\.0))
        #expect(history.points.map(\.1) == series.map(\.1))
    }

    @Test func workoutThatChangesThePredictionBecomesAnEvent() throws {
        let efforts = [effort(.race, seconds: 3_000, day: 0), effort(.threshold, seconds: 2_880, day: 20)]
        let history = predictionHistory(distance: 10_000, efforts: efforts, from: start, to: start.adding(days: 40))
        let event = try #require(history.events.first)
        #expect(history.events.count == 1)
        #expect(event.day == start.adding(days: 20))
        #expect(event.kind == .threshold)
        #expect(event.kilometers == nil)
        #expect(event.change < 0)
        #expect(event.seconds == history.points[20].1)
        #expect(event.change == history.points[20].1 - history.points[19].1)
    }

    @Test func raceKeepsItsOwnDistanceAndWinsOverTheSplitsOfTheDay() throws {
        let efforts = [effort(.threshold, seconds: 3_000, day: 0), effort(.split5k, seconds: 2_700, day: 10), effort(.race, seconds: 2_760, day: 10)]
        let event = try #require(predictionHistory(distance: 10_000, efforts: efforts, from: start, to: start.adding(days: 15)).events.first)
        #expect(event.kind == .race)
        #expect(event.kilometers == 10)
    }

    @Test func resultThatLeavesTheWindowHasNoWorkout() throws {
        let efforts = [effort(.race, seconds: 3_000, day: 0), effort(.threshold, seconds: 2_700, day: 5, until: 24)]
        let events = predictionHistory(distance: 10_000, efforts: efforts, from: start, to: start.adding(days: 40)).events
        let last = try #require(events.last)
        #expect(events.map(\.kind) == [.threshold, nil])
        #expect(last.day == start.adding(days: 25))
        #expect(last.change > 0)
    }

    @Test func workoutThatDoesNotCountIsNotTheCause() throws {
        let efforts = [effort(.race, seconds: 3_000, day: 0), effort(.threshold, seconds: 2_700, day: 5, until: 24), effort(.split5k, seconds: 3_600, day: 25)]
        let last = try #require(predictionHistory(distance: 10_000, efforts: efforts, from: start, to: start.adding(days: 30)).events.last)
        #expect(last.day == start.adding(days: 25))
        #expect(last.kind == nil)
    }

    @Test func dailyDriftIsNotAnEvent() {
        let efforts = [effort(.race, seconds: 3_000, day: 0), effort(.threshold, seconds: 2_970, day: 0)]
        let history = predictionHistory(distance: 10_000, efforts: efforts, from: start, to: start.adding(days: 100))
        #expect(history.points.first?.1 != history.points.last?.1)
        #expect(history.events.isEmpty)
    }
}
