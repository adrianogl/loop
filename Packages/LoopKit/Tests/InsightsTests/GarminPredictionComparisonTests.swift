import Foundation
import Storage
import SwiftData
import Testing
import LoopCore
@testable import Insights

private func garmin(daysAgo offset: Int, time5K: Int?, time10K: Int? = nil) -> GarminRacePredictionRecord {
    GarminRacePredictionRecord(day: daysAgo(offset).iso, time5K: time5K, time10K: time10K)
}

@Suite struct GarminPredictionComparisonTests {
    @Test func seriesKeepsThePeriodAndShiftsTheYearBefore() throws {
        let context = try makeContext([
            garmin(daysAgo: 0, time5K: 1_200),
            garmin(daysAgo: 10, time5K: 1_210),
            garmin(daysAgo: 400, time5K: 1_300),
            garmin(daysAgo: 365, time5K: 1_290),
            garmin(daysAgo: 800, time5K: 1_400),
        ])

        let series = try garminPredictionSeries(.prediction5k, context: context, start: daysAgo(30), today: fixtureToday)

        #expect(series.points.map(\.0) == [daysAgo(10), daysAgo(0)])
        #expect(series.points.map(\.1) == [1_210, 1_200])
        #expect(series.lastYear.map(\.0) == [daysAgo(0)])
        #expect(series.lastYear.map(\.1) == [1_290])
    }

    @Test func otherDistancesHaveNoGarminSeries() throws {
        let context = try makeContext([garmin(daysAgo: 0, time5K: 1_200)])

        #expect(try garminPredictionSeries(.prediction1k, context: context, start: daysAgo(30), today: fixtureToday).isEmpty)
        #expect(try latestGarminPrediction(.prediction3k, context: context, today: fixtureToday) == nil)
    }

    @Test func latestSkipsDaysWithoutTheDistance() throws {
        let context = try makeContext([
            garmin(daysAgo: 0, time5K: 1_200, time10K: nil),
            garmin(daysAgo: 2, time5K: 1_220, time10K: 2_500),
        ])

        #expect(try latestGarminPrediction(.prediction5k, context: context, today: fixtureToday) == 1_200)
        #expect(try latestGarminPrediction(.prediction10k, context: context, today: fixtureToday) == 2_500)
        #expect(try latestGarminPrediction(.predictionFull, context: context, today: fixtureToday) == nil)
    }

    @Test func differenceIsGarminMinusLoopOnMatchingDays() {
        let loop = [(daysAgo(2), 1_250.0), (daysAgo(1), 1_240.0), (daysAgo(0), 1_230.0)]
        let garmin = [(daysAgo(2), 1_240.0), (daysAgo(0), 1_250.5)]

        #expect(predictionDifferences(loop: loop, garmin: garmin).map(\.1) == [-10, 20.5])
        #expect(predictionDifferenceRange(loop: loop, garmin: garmin) == -10...21)
        #expect(predictionDifferenceRange(loop: loop, garmin: []) == nil)
    }

    @Test func shiftMovesTheYearBeforeOntoThePeriod() {
        let values = [(daysAgo(400), 1.0), (daysAgo(380), 2.0), (daysAgo(365), 3.0), (daysAgo(300), 4.0)]

        let shifted = shiftedOneYear(values, start: daysAgo(20), today: fixtureToday)

        #expect(shifted.map(\.0) == [daysAgo(15), daysAgo(0)])
        #expect(shifted.map(\.1) == [2, 3])
    }
}
