import Foundation
import Storage
import SwiftData
import Testing
import LoopCore
import Metrics
@testable import Insights

@Suite struct CalculationHistoryTests {
    private let past = fixtureToday.adding(days: -90)

    private func values(extraDaysAgo: Int?) throws -> [IndicatorKind: Double?] {
        var runs = everyOtherDay(over: 600) { id, offset in run(id: id, daysAgo: offset, split5k: 1_500, vo2max: 40 + Double(offset % 30)) }
        if let extraDaysAgo { runs.append(run(id: 9_999, daysAgo: extraDaysAgo, split5k: 1_200, vo2max: 60)) }
        let state = try overallState(context: try makeContext(runs), today: fixtureToday, comparedWith: past)
        return Dictionary(uniqueKeysWithValues: state.indicators.map { indicator in
            (indicator.kind, indicator.delta.flatMap { delta in indicator.today.map { $0 - delta } })
        })
    }

    @Test func everyRunThatChangesTheOldestPointIsInsideTheDeclaredWindow() throws {
        let base = try values(extraDaysAgo: nil)
        var changes: Set<IndicatorKind> = []
        for daysAgo in [91, 119, 121, 201, 301, 453, 457, 501] {
            let changed = try values(extraDaysAgo: daysAgo)
            for kind in IndicatorKind.allCases where changed[kind] != base[kind] {
                let start = CalculationHistory.indicatorStart(kind, on: past)
                #expect(start.map { $0 <= fixtureToday.adding(days: -daysAgo) } ?? true, "\(kind) \(daysAgo)")
                changes.insert(kind)
            }
        }
        #expect(changes.isSuperset(of: [.racePrediction, .vo2max, .monthlyVolume]))
    }

    @Test func everyRunThatChangesTheReadinessLoadIsInsideTheWindow() {
        let day = fixtureToday
        let window = CalculationHistory.readinessLoad(from: day, to: day)
        let base = Dictionary(uniqueKeysWithValues: (1...60).map { (day.adding(days: -$0), 10.0) })
        for daysAgo in 1...60 {
            var load = base
            load[day.adding(days: -daysAgo)] = 200
            let changed = acuteChronicRatio(dailyLoad: load, on: day.adding(days: -1)) != acuteChronicRatio(dailyLoad: base, on: day.adding(days: -1))
            #expect(changed == window.contains(day.adding(days: -daysAgo)), "\(daysAgo)")
        }
    }

    @Test func windowsFollowTheCalculation() {
        #expect(CalculationHistory.indicatorStart(.racePrediction, on: fixtureToday) == fixtureToday.adding(days: -365))
        #expect(CalculationHistory.indicatorStart(.monthlyVolume, on: fixtureToday) == fixtureToday.adding(days: -29))
        #expect(CalculationHistory.indicatorStart(.fitness, on: fixtureToday) == nil && CalculationHistory.metricStart(.vo2max, from: fixtureToday) == nil)
        #expect(CalculationHistory.metricStart(.cadence, from: fixtureToday) == fixtureToday.adding(days: -27))
        #expect(CalculationHistory.metricStart(.hrv, from: fixtureToday) == fixtureToday.adding(days: -6))
        #expect(CalculationHistory.metricStart(.zoneDistribution, from: fixtureToday) == fixtureToday.adding(days: -27))
        #expect(CalculationHistory.previousZonesStart(windowStart: fixtureToday.adding(days: -9), today: fixtureToday) == fixtureToday.adding(days: -19))
    }
}
