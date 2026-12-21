import FITReader
import Testing
import LoopCore
@testable import WorkoutAnalysis

private func kilometers(distance: Double, seconds: Double = 2_640, heartRate: Int? = 150) -> [WorkoutBlock] {
    [WorkoutBlock(
        kind: .active, ordinal: 1, label: "Km", prescribed: nil, laps: [],
        seconds: seconds, distance: distance, avgSpeed: distance / seconds,
        avgHeartRate: heartRate, maxHeartRate: nil, dominantZone: nil, status: .noTarget
    )]
}

private func occurrence(_ id: Int64, distance: Double = 8_000, seconds: Double = 2_640, heartRate: Int? = 150) -> WorkoutOccurrence {
    WorkoutOccurrence(activityId: id, day: Day(iso: "2026-12-01")!, blocks: kilometers(distance: distance, seconds: seconds, heartRate: heartRate))
}

@Suite struct FreeRunEfficiencyTests {
    @Test func fasterAtTheSameHeartRateIsMoreEfficient() throws {
        let result = try #require(freeRunEfficiency(blocks: kilometers(distance: 8_400), previous: [occurrence(1), occurrence(2)]))

        #expect(result.trend == .moreEfficient)
        #expect(result.percent == 5)
        #expect(result.comparisons == 2)
    }

    @Test func higherHeartRateAtTheSamePaceIsLessEfficient() throws {
        let result = try #require(freeRunEfficiency(blocks: kilometers(distance: 8_000, heartRate: 159), previous: [occurrence(1)]))

        #expect(result.trend == .lessEfficient)
        #expect(result.percent == 6)
        #expect(result.heartRate == 159)
        #expect(result.expectedHeartRate == 150)
        #expect(result.heartRateDelta == 9)
    }

    @Test func twoPercentEitherWayIsStable() throws {
        let faster = try #require(freeRunEfficiency(blocks: kilometers(distance: 8_160), previous: [occurrence(1)]))
        let slower = try #require(freeRunEfficiency(blocks: kilometers(distance: 7_840), previous: [occurrence(1)]))

        #expect(faster.trend == .stable)
        #expect(slower.trend == .stable)
    }

    @Test func justPastTwoPercentLeavesStable() throws {
        let faster = try #require(freeRunEfficiency(blocks: kilometers(distance: 8_170), previous: [occurrence(1)]))
        let slower = try #require(freeRunEfficiency(blocks: kilometers(distance: 7_830), previous: [occurrence(1)]))

        #expect(faster.trend == .moreEfficient)
        #expect(slower.trend == .lessEfficient)
    }

    @Test func comparesAgainstTheMedianAndKeepsTheDistanceRange() throws {
        let previous = [
            occurrence(1, distance: 7_000, seconds: 2_310),
            occurrence(2, distance: 9_000, seconds: 2_970),
            occurrence(3, distance: 8_000, seconds: 2_640, heartRate: 120),
        ]
        let result = try #require(freeRunEfficiency(blocks: kilometers(distance: 8_000), previous: previous))

        #expect(result.comparisons == 3)
        #expect(result.trend == .stable)
        #expect(result.shortestMeters == 7_000)
        #expect(result.longestMeters == 9_000)
    }

    @Test func withoutSimilarRunsOrHeartRateThereIsNoComparison() {
        #expect(freeRunEfficiency(blocks: kilometers(distance: 8_000), previous: []) == nil)
        #expect(freeRunEfficiency(blocks: kilometers(distance: 8_000, heartRate: nil), previous: [occurrence(1)]) == nil)
        #expect(freeRunEfficiency(blocks: kilometers(distance: 8_000), previous: [occurrence(1, heartRate: nil)]) == nil)
    }
}
