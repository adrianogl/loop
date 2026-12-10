import Testing
import TrainingCore
@testable import Metrics

private let origin = Day(year: 2024, month: 1, day: 1)
private let targets = [1_000.0, 5_000, 5_001, 10_000, 21_097.5, 42_000, 42_195]
private let kinds: [EffortKind] = [.race, .split5k, .split1k, .threshold, .interval]

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state
    }
}

private func shuffledEfforts(seed: UInt64, count: Int, spanDays: Int) -> [Effort] {
    var generator = SeededGenerator(state: seed)
    let raceDistances = [5_000.0, 10_000, 15_000, 21_097.5, 21_500, 42_195]
    return (0..<count).map { _ in
        let kind = kinds.randomElement(using: &generator)!
        let distance: Double = switch kind {
        case .race: raceDistances.randomElement(using: &generator)!
        case .split5k: 5_000
        case .split1k: 1_000
        case .threshold: Double(Int.random(in: 3...12, using: &generator)) * 1_000
        case .interval: Double(Int.random(in: 2...10, using: &generator)) * 200
        }
        let pace = Double(Int.random(in: 200...330, using: &generator))
        let seconds = Int.random(in: 0..<40, using: &generator) == 0 ? 0 : (distance / 1_000 * pace).rounded()
        return Effort(distance: distance, seconds: seconds, day: origin.adding(days: Int.random(in: 0..<spanDays, using: &generator)), kind: kind)
    }
}

private func referenceSeries(distance: Double, efforts: [Effort], days: [Day]) -> [(Day, Double)] {
    days.compactMap { day in predict(distance: distance, efforts: efforts, on: day).map { (day, $0) } }
}

@Suite struct PredictionWindowTests {
    @Test(arguments: [UInt64(1), 7, 42, 2_026])
    func longSeriesMatchesPredictOnEveryDay(seed: UInt64) {
        let efforts = shuffledEfforts(seed: seed, count: 900, spanDays: 900)
        let from = origin.adding(days: -10)
        let to = origin.adding(days: 1_300)
        let days = (0...from.days(until: to)).map { from.adding(days: $0) }
        for target in targets {
            let series = predictionSeries(distance: target, efforts: efforts, from: from, to: to)
            let reference = referenceSeries(distance: target, efforts: efforts, days: days)
            #expect(series.map(\.0) == reference.map(\.0))
            #expect(series.map(\.1) == reference.map(\.1))
        }
    }

    @Test func tiesKeepTheSameEffortAsPredict() {
        let day = origin.adding(days: 20)
        let efforts = [
            Effort(distance: 5_000, seconds: 1_500, day: day, kind: .split5k),
            Effort(distance: 5_000, seconds: 1_500, day: day, kind: .split5k),
            Effort(distance: 5_000, seconds: 1_500, day: day.adding(days: -3), kind: .split5k),
            Effort(distance: 10_000, seconds: 3_000, day: day, kind: .race),
            Effort(distance: 10_500, seconds: 3_100, day: day.adding(days: -1), kind: .race),
            Effort(distance: 9_600, seconds: 2_900, day: day.adding(days: -2), kind: .race),
            Effort(distance: 10_000, seconds: 3_000, day: day.adding(days: -2), kind: .race),
        ]
        let days = (0...400).map { origin.adding(days: $0) }
        for target in targets {
            let series = predictions(distance: target, efforts: efforts, on: days)
            let reference = referenceSeries(distance: target, efforts: efforts, days: days)
            #expect(series.map(\.0) == reference.map(\.0))
            #expect(series.map(\.1) == reference.map(\.1))
        }
    }

    @Test func sparseUnsortedDaysMatchPredict() {
        let efforts = shuffledEfforts(seed: 99, count: 600, spanDays: 700)
        let days = stride(from: 800, through: 0, by: -7).map { origin.adding(days: $0) } + [origin.adding(days: 333)]
        for target in targets {
            let series = predictions(distance: target, efforts: efforts, on: days)
            let reference = referenceSeries(distance: target, efforts: efforts, days: days.sorted())
            #expect(series.map(\.0) == reference.map(\.0))
            #expect(series.map(\.1) == reference.map(\.1))
        }
    }

    @Test func emptyRangeReturnsNothing() {
        let efforts = shuffledEfforts(seed: 3, count: 10, spanDays: 10)
        #expect(predictionSeries(distance: 10_000, efforts: efforts, from: origin.adding(days: 5), to: origin).isEmpty)
    }
}
