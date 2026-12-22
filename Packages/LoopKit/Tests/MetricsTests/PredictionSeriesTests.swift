import Testing
import LoopCore
@testable import Metrics

private let start = Day(year: 2026, month: 11, day: 1)

@Test func predictionSeriesSkipsDaysWithoutEfforts() {
    let effort = Effort(distance: 10_000, seconds: 3000, day: start.adding(days: 3), kind: .race)
    let series = predictionSeries(distance: 21_100, efforts: [effort], from: start, to: start.adding(days: 6))
    #expect(series.map(\.0) == (3...6).map { start.adding(days: $0) })
}

@Test func predictionSeriesMatchesPredictOnEachDay() {
    let efforts = [
        Effort(distance: 10_000, seconds: 3000, day: start, kind: .race),
        Effort(distance: 5_000, seconds: 1400, day: start.adding(days: 2), kind: .split5k),
    ]
    let end = start.adding(days: 5)
    let series = predictionSeries(distance: 21_100, efforts: efforts, from: start, to: end)
    #expect(series.count == 6)
    for (day, value) in series {
        #expect(value == predict(distance: 21_100, efforts: efforts, on: day))
    }
}

@Test func slowTrainingSplitNeverSlowsThePrediction() throws {
    let threshold = Effort(distance: 10_000, seconds: 2_410, day: start, kind: .threshold)
    let slow = Effort(distance: 5_000, seconds: 1_240, day: start, kind: .split5k)
    let fast = Effort(distance: 5_000, seconds: 1_120, day: start, kind: .split5k)

    #expect(predict(distance: 10_000, efforts: [threshold, slow], on: start) == 2_410)
    #expect(try #require(predict(distance: 10_000, efforts: [threshold, fast], on: start)) < 2_410)
    #expect(predictionSeries(distance: 10_000, efforts: [threshold, slow], from: start, to: start).map(\.1) == [2_410])
}

@Test func splitsPredictAloneWhenThereIsNothingElse() throws {
    let split = Effort(distance: 5_000, seconds: 1_240, day: start, kind: .split5k)

    #expect(try #require(predict(distance: 10_000, efforts: [split], on: start)) == riegel(seconds: 1_240, from: 5_000, to: 10_000))
}

@Test func marathonFadesMoreThanTheHalfWithoutAJump() {
    let ten = 2_410.0

    #expect(raceEquivalent(seconds: ten, from: 10_000, to: 21_097.5) == riegel(seconds: ten, from: 10_000, to: 21_097.5))
    #expect(abs(raceEquivalent(seconds: ten, from: 10_000, to: 42_195) - riegel(seconds: ten, from: 10_000, to: 42_195, exponent: 1.08)) < 0.01)
    #expect(raceEquivalent(seconds: ten, from: 10_000, to: 21_200) - raceEquivalent(seconds: ten, from: 10_000, to: 21_100) < 40)
    #expect(raceEquivalent(seconds: 11_652, from: 42_195, to: 21_097.5) == riegel(seconds: 11_652, from: 42_195, to: 21_097.5))
    #expect(raceEquivalent(seconds: 9_000, from: 32_000, to: 42_195) == riegel(seconds: 9_000, from: 32_000, to: 42_195))
}
