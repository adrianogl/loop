import Insights
import LoopCore
import Testing

@Suite struct ZoneShiftTests {
    private let today = Day(year: 2026, month: 3, day: 20)

    private func run(_ daysAgo: Int, _ seconds: [Double]) -> ZoneSeconds {
        ZoneSeconds(day: today.adding(days: -daysAgo), seconds: seconds)
    }

    @Test func comparesWithPreviousPeriodOfSameLength() throws {
        let shift = try #require(zoneShift(
            runs: [run(0, [30, 30, 20, 10, 10]), run(9, [10, 10, 30, 30, 20]), run(10, [10, 10, 30, 30, 20]), run(19, [10, 10, 30, 30, 20])],
            windowStart: today.adding(days: -9), today: today
        ))
        #expect(shift.now == [20, 20, 25, 20, 15])
        #expect(shift.before == [10, 10, 30, 30, 20])
        #expect(shift.easyNow == 40)
        #expect(shift.easyBefore == 20)
        #expect(shift.easyTrend == .better)
    }

    @Test func hidesPreviousPeriodWithoutFullHistory() throws {
        let shift = try #require(zoneShift(
            runs: [run(0, [50, 50, 0, 0, 0]), run(12, [0, 0, 50, 50, 0])], windowStart: today.adding(days: -9), today: today
        ))
        #expect(shift.before == nil)
        #expect(shift.easyTrend == .unknown)
        #expect(shift.trend(zone: 4) == .unknown)
    }

    @Test func moreEasyTimeIsBetterAndMoreHardTimeIsWorse() {
        let shift = ZoneShift(now: [15, 20, 34, 20, 11], before: [5, 23, 24, 26, 22])
        #expect((0..<5).map { shift.trend(zone: $0) } == [.better, .worse, .worse, .better, .better])
    }

    @Test func smallChangeIsStable() {
        let shift = ZoneShift(now: [20, 34, 28, 16, 2], before: [20, 32, 29, 18, 1])
        #expect(shift.easyTrend == .same)
        #expect((0..<5).allSatisfy { shift.trend(zone: $0) == .same })
    }

    @Test func noTimeInPeriodHasNoShift() {
        #expect(zoneShift(runs: [run(30, [10, 0, 0, 0, 0])], windowStart: today.adding(days: -9), today: today) == nil)
    }

    @Test func watchZonesAreUsedOnlyWithoutThreshold() throws {
        let record = InsightsTests.run(id: 1, daysAgo: 1)
        record.zoneSeconds = [10, 20, 30, 40, 50]
        record.thresholdZoneSeconds = []
        let context = try makeContext([record])

        #expect(try runZoneSeconds([record], context: context, today: fixtureToday).map(\.seconds) == [[10, 20, 30, 40, 50]])
    }
}
