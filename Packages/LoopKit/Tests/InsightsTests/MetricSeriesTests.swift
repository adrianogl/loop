import Foundation
import Storage
import SwiftData
import Testing
import LoopCore
@testable import Insights

@Suite struct MetricSeriesTests {
    @Test(arguments: [MetricKind.vo2max, .hrv])
    func metricSeriesHasMovingAverage(_ kind: MetricKind) throws {
        var models: [any PersistentModel] = []
        for offset in 0...120 {
            let value = 50 + 0.05 * Double(120 - offset) + (offset.isMultiple(of: 3) ? 1 : -1)
            models.append(run(id: Int64(offset + 1), daysAgo: offset, vo2max: value))
            let band: ClosedRange<Double> = offset == 0 ? 55...68 : 40...60
            models.append(daily(daysAgo: offset, hrv: value, balanced: band))
        }
        models.append(race(name: "Prova", inDays: 30))
        let context = try makeContext(models)

        let series = try metricSeries(kind, context: context, today: fixtureToday, period: .sixMonths)

        #expect(series.kind == kind)
        #expect(series.points.count == 121)
        #expect(series.trend.count == (kind == .hrv ? 115 : 121))
        #expect(series.points.first?.0 == daysAgo(120))
        #expect(series.points.last?.0 == fixtureToday)
        #expect(series.stats.current == series.trend.last?.1)
        #expect(series.stats.minimum! <= series.stats.average! && series.stats.average! <= series.stats.maximum!)
        #expect(!series.monthly.isEmpty)
        #expect(series.lastYear.isEmpty)
        #expect(series.reading.contains("subiu"))
        if kind == .hrv {
            #expect(series.normalBand == 55...68)
        } else {
            #expect(series.normalBand == nil)
            #expect(series.points.last!.1 < 60)
        }
    }

    @Test func oneOddRunDoesNotMoveTheTrend() throws {
        let models: [any PersistentModel] = (0...20).map { offset in
            let record = run(id: Int64(offset + 1), daysAgo: offset * 3)
            record.averageRunningCadenceInStepsPerMinute = offset == 0 ? 120 : 170
            return record
        }
        let series = try metricSeries(.cadence, context: try makeContext(models), today: fixtureToday, period: .sixMonths)

        #expect(series.trendRule == .runs)
        #expect(series.points.last?.1 == 120)
        #expect(series.trend.allSatisfy { $0.1 == 170 })
        #expect(series.stats.current == 170 && series.stats.change == 0)
        #expect(series.stats.minimum == 120 && series.stats.maximum == 170)
    }

    @Test func trendUsesTheRunsBeforeThePeriod() throws {
        let models: [any PersistentModel] = [(25, 160.0), (22, 160), (19, 180)].enumerated().map { index, item in
            let record = run(id: Int64(index + 1), daysAgo: item.0)
            record.averageRunningCadenceInStepsPerMinute = item.1
            return record
        }
        let series = try metricSeries(.cadence, context: try makeContext(models), today: fixtureToday, period: .plan, planStart: daysAgo(20))

        #expect(series.points.map(\.1) == [180])
        #expect(series.trend.map(\.1) == [160])
    }

    @Test func planPeriodStartsOnThePlanStart() throws {
        let models: [any PersistentModel] = (0...120).map { daily(daysAgo: $0, restingHR: 50) }
        let context = try makeContext(models)

        let series = try metricSeries(.restingHeartRate, context: context, today: fixtureToday, period: .plan, planStart: daysAgo(20))

        #expect(series.points.first?.0 == daysAgo(20))
        #expect(series.points.count == 21)
    }

    @Test func planWindowFallsBackToSixMonthsWithoutAPlanAndCapsAtToday() {
        #expect(MetricPeriod.plan.windowStart(today: fixtureToday, planStart: nil) == MetricPeriod.sixMonths.windowStart(today: fixtureToday, planStart: nil))
        #expect(MetricPeriod.plan.windowStart(today: fixtureToday, planStart: fixtureToday.adding(days: 3)) == fixtureToday)
        #expect(MetricPeriod.all.windowStart(today: fixtureToday, planStart: daysAgo(5)) == nil)
        #expect(MetricPeriod.sixMonths.windowStart(today: fixtureToday, planStart: daysAgo(5)) == fixtureToday.adding(days: -181))
    }

    @Test func movingAverageUsesLastSevenDays() throws {
        let values: [Double] = [10, 20, 30, 40, 50, 60, 70, 80]
        let models: [any PersistentModel] = values.enumerated().map { index, value in
            daily(daysAgo: values.count - 1 - index, restingHR: Int(value))
        }
        let context = try makeContext(models)

        let series = try metricSeries(.restingHeartRate, context: context, today: fixtureToday, period: .sixMonths)

        #expect(series.trend.map(\.1) == [40, 50])
        #expect(series.stats.change == 10)
    }

    @Test func lastYearShiftsWindowAndMonthlyAverages() throws {
        let models: [any PersistentModel] = [
            daily(daysAgo: 0, sleepScore: 80),
            daily(daysAgo: 1, sleepScore: 70),
            daily(daysAgo: 600, sleepScore: 10),
        ] + (365...371).map { daily(daysAgo: $0, sleepScore: 60) }
        let context = try makeContext(models)

        let series = try metricSeries(.sleep, context: context, today: fixtureToday, period: .sixMonths)

        #expect(series.points.map(\.1) == [70, 80])
        #expect(series.lastYear.count == 1)
        #expect(series.lastYear.first?.0 == fixtureToday)
        #expect(series.lastYear.first?.1 == 60)
        #expect(series.monthly.count == 1)
        #expect(series.monthly.first?.0 == Day(year: 2026, month: 11, day: 1))
        #expect(series.monthly.first?.1 == 75)
    }

    @Test func predictionKindUsesEfforts() throws {
        let context = try makeContext(improvingRuns())

        let series = try metricSeries(.prediction5k, context: context, today: fixtureToday, period: .sixMonths)

        #expect(series.points.last?.1 == 1_500)
        #expect(series.reading.contains("ficou mais rápida"))
    }

    @Test func shortPredictionsUseTheSameEfforts() throws {
        let context = try makeContext(improvingRuns())
        let one = try metricSeries(.prediction1k, context: context, today: fixtureToday, period: .sixMonths)
        let three = try metricSeries(.prediction3k, context: context, today: fixtureToday, period: .sixMonths)
        let five = try metricSeries(.prediction5k, context: context, today: fixtureToday, period: .sixMonths)
        let oneLast = try #require(one.points.last?.1)
        let threeLast = try #require(three.points.last?.1)
        let fiveLast = try #require(five.points.last?.1)
        #expect(oneLast < threeLast && threeLast < fiveLast)
        #expect(MetricKind.predictionKinds == [.prediction1k, .prediction3k, .prediction5k, .prediction10k, .predictionHalf, .predictionFull])
    }
}
