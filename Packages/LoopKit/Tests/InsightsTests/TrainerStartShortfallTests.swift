import Foundation
import LoopCore
import Testing
@testable import Insights

@Suite struct TrainerStartShortfallTests {
    private let monday = Day(year: 2026, month: 11, day: 9)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let paces = TrainerPaces(easy: 360, long: 360, threshold: 300, vo2max: 276)
    private let overrides: [TrainerPaceKind: Double] = [.easy: 360, .long: 360, .threshold: 300]

    private var target: TrainerTarget {
        TrainerTarget(kind: .text, name: "Ciclo", cycle: TrainerCycleSettings(focus: .performance, referenceMeters: 10_000, weeks: 8, continuous: true, increaseMeters: 5_000, maximumPeakMeters: 60_000))
    }

    private func preference(_ runs: Int, optional: Bool = false) -> TrainerDayPreference {
        TrainerDayPreference(runs: runs, optional: optional, offDays: [7], longDay: 6)
    }

    private func ranges(optionalAt runs: Int? = nil) -> [Int: TrainerVolumeRange] {
        Dictionary(uniqueKeysWithValues: (3...6).map { count in
            (count, TrainerEngine.volumeRange(structure: TrainerEngine.suggestedStructure(preference(count, optional: count == runs)), paces: paces, target: target))
        })
    }

    private func firstWeekMeters(runs: Int, startMeters: Double) -> Double {
        let days = preference(runs)
        let plan = TrainerEngine.create(
            target: target, structure: TrainerEngine.suggestedStructure(days), strength: [], history: TrainerHistory(runs: []), today: monday, now: now,
            startMeters: startMeters, peakMeters: max(startMeters, 40_000), dayPreference: days, paceOverrides: overrides
        )
        return plan.workouts.filter { $0.day >= monday && $0.day < monday.adding(days: 7) }.reduce(0) { $0 + $1.totalMeters }
    }

    @Test func startBelowTheStructureMinimumIsAShortfall() throws {
        let ranges = ranges()
        let five = try #require(ranges[5])

        let shortfall = try #require(TrainerEngine.startShortfall(ranges: ranges, current: 5, startMeters: 15_000))

        #expect(shortfall.minimumMeters == five.minimum)
        #expect(five.minimum > 15_000)
        #expect(firstWeekMeters(runs: 5, startMeters: 15_000) > 15_000)
    }

    @Test(arguments: 3...6)
    func theMinimumIsAVolumeTheEngineRespects(runs: Int) throws {
        let range = try #require(ranges()[runs])

        #expect(TrainerEngine.startShortfall(ranges: ranges(), current: runs, startMeters: range.minimum) == nil)
        #expect(firstWeekMeters(runs: runs, startMeters: range.minimum) <= range.minimum + 500)
    }

    @Test func suggestsTheLargestRunCountThatFits() throws {
        let ranges = ranges()
        let four = try #require(ranges[4])
        let three = try #require(ranges[3])

        #expect(TrainerEngine.startShortfall(ranges: ranges, current: 6, startMeters: four.minimum)?.suggestedRuns == 4)
        #expect(TrainerEngine.startShortfall(ranges: ranges, current: 5, startMeters: three.minimum)?.suggestedRuns == 3)
        #expect(TrainerEngine.startShortfall(ranges: ranges, current: 5, startMeters: three.minimum - 1_000)?.suggestedRuns == nil)
        #expect(TrainerEngine.startShortfall(ranges: ranges, current: 3, startMeters: three.minimum - 1_000)?.minimumMeters == three.minimum)
    }
}
