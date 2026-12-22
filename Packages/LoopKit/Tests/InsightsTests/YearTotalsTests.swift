import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
import Testing

@Suite struct YearTotalsTests {
    private static func record(_ id: Int64, _ type: String, day: Day, meters: Double = 0, seconds: Double) -> ActivityRecord {
        let start = Calendar(identifier: .gregorian).date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 7)) ?? .now
        let record = ActivityRecord(activityId: id, typeKey: type, name: type, start: start, distance: meters, duration: seconds)
        record.localDay = day.iso
        return record
    }

    @Test func sumsRunsAndStrengthOfTheYearOnly() throws {
        let context = ModelContext(try TrainingSchema.container(inMemory: true))
        [
            Self.record(1, "running", day: Day(year: 2026, month: 1, day: 1), meters: 10_000, seconds: 3_000),
            Self.record(2, "treadmill_running", day: Day(year: 2026, month: 12, day: 31), meters: 5_000, seconds: 1_500),
            Self.record(3, "strength_training", day: Day(year: 2026, month: 6, day: 2), seconds: 2_700),
            Self.record(4, "cycling", day: Day(year: 2026, month: 6, day: 3), meters: 20_000, seconds: 3_600),
            Self.record(5, "running", day: Day(year: 2025, month: 12, day: 31), meters: 8_000, seconds: 2_400),
            Self.record(6, "strength_training", day: Day(year: 2027, month: 1, day: 1), seconds: 2_700),
        ].forEach(context.insert)

        let totals = try yearTotals(context: context, year: 2026)

        #expect(totals == YearTotals(runKm: 15, runs: 2, runSeconds: 4_500, strengthDays: [3: Day(year: 2026, month: 6, day: 2)], strengthSeconds: 2_700))
    }

    @Test func setTotalOnlyExistsWhenEveryWorkoutWasCounted() {
        #expect(strengthSetTotal(ids: [1, 2], counts: [1: 20, 2: 18, 9: 50]) == 38)
        #expect(strengthSetTotal(ids: [1, 2, 3], counts: [1: 20, 2: 18]) == nil)
        #expect(strengthSetTotal(ids: [1, 2], counts: [1: 20, 2: 0]) == 20)
    }
}
