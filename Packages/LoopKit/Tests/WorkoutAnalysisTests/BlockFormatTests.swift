import FITReader
import Foundation
import LoopCore
import Storage
import Testing
@testable import WorkoutAnalysis

private func blocks(_ meters: [Double], rest: Double = 0, heartRate: Int = 160) -> [WorkoutBlock] {
    meters.enumerated().flatMap { index, meters -> [WorkoutBlock] in
        let active = block(.active, .distance(meters: meters), label: "Tiro \(index + 1)", seconds: meters / 4, distance: meters, heartRate: heartRate)
        guard index > 0, rest > 0 else { return [active] }
        return [block(.recovery, .time(seconds: rest), label: "Recuperação \(index)", seconds: rest, distance: 0, heartRate: 130), active]
    }
}

private func block(_ kind: BlockKind, _ duration: StepDuration, label: String, seconds: Double, distance: Double, heartRate: Int) -> WorkoutBlock {
    WorkoutBlock(
        kind: kind, ordinal: 1, label: label,
        prescribed: PrescribedStep(index: 0, intensity: kind == .active ? .active : .rest, duration: duration, target: .open),
        laps: [], seconds: seconds, distance: distance, avgSpeed: distance / seconds,
        avgHeartRate: heartRate, maxHeartRate: heartRate + 5, dominantZone: nil, status: .noTarget
    )
}

private func record(_ name: String, meters: [Double], rest: Double) throws -> ActivityRecord {
    var steps: [PrescribedStep] = []
    var laps: [LapSummary] = []
    var offset = 0.0
    for (index, block) in blocks(meters, rest: rest).enumerated() {
        guard var step = block.prescribed else { continue }
        step.index = index
        steps.append(step)
        laps.append(LapSummary(stepIndex: index, intensity: step.intensity, startOffset: offset, timerSeconds: block.seconds, distance: block.distance, avgHeartRate: 160))
        offset += block.seconds
    }
    let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps), laps: laps)
    return ActivityRecord(activityId: 1, typeKey: "running", name: name, distance: meters.reduce(0, +), structureData: try JSONEncoder().encode(structure))
}

@Suite struct BlockFormatTests {
    @Test func shortRepsAreNotComparedWithLongBlocks() {
        let short = blocks(Array(repeating: 400, count: 12), rest: 60)
        let long = blocks([1_500, 1_500, 1_500], rest: 180)

        #expect(!isHeartRateComparable(short, long))
        #expect(isHeartRateComparable(short, blocks(Array(repeating: 400, count: 8), rest: 60)))
    }

    @Test func mixedBlocksCompareByTheirTypicalSize() {
        #expect(isHeartRateComparable(blocks([3_000, 2_000, 1_000], rest: 150), blocks([2_000, 2_000, 2_000], rest: 120)))
        #expect(!isHeartRateComparable(blocks([1_000, 1_000, 1_000], rest: 60), blocks([2_000, 2_000, 2_000], rest: 60)))
    }

    @Test func pauseMustBeSimilar() {
        let reference = blocks([1_000, 1_000, 1_000], rest: 60)

        #expect(isHeartRateComparable(reference, blocks([1_000, 1_000, 1_000], rest: 90)))
        #expect(!isHeartRateComparable(reference, blocks([1_000, 1_000, 1_000], rest: 180)))
        #expect(!isHeartRateComparable(reference, blocks([1_000])))
    }

    @Test func continuousRunsAndLongBlocksCompareAsBefore() {
        #expect(isHeartRateComparable(blocks([8_000]), blocks([12_000])))
        #expect(isHeartRateComparable(blocks([10_000, 8_000], rest: 60), blocks([16_000])))
        #expect(isHeartRateComparable([], blocks([400, 400], rest: 60)))
    }

    @Test func recordsNeedTheSameKindOfBase() throws {
        let short = try record("Tiros de 400 m", meters: Array(repeating: 400, count: 6), rest: 60)
        let long = try record("Tiros de 1,5 km", meters: [1_500, 1_500, 1_500], rest: 180)
        let easy = ActivityRecord(activityId: 2, typeKey: "running", name: "Rodagem", distance: 8_000)
        let other = ActivityRecord(activityId: 3, typeKey: "running", name: "Rodagem", distance: 12_000)

        #expect(blockWork(short) != nil)
        #expect(!isHeartRateComparable(short, long))
        #expect(isHeartRateComparable(short, short))
        #expect(!isHeartRateComparable(short, easy))
        #expect(isHeartRateComparable(easy, other))
    }

    @Test func analysisIgnoresEarlierWorkoutsWithAnotherFormat() {
        let today = blocks([400, 400, 400], rest: 60, heartRate: 150)
        let otherFormat = blocks([1_500, 1_500, 1_500], rest: 180, heartRate: 170)
        let sameFormat = blocks([400, 400, 400, 400], rest: 60, heartRate: 158)
        func delta(_ previous: [[WorkoutBlock]]) -> Double? {
            assess(today, context: AssessmentContext(previous: previous)).positives
                .first { $0.kind == .lowerHeartRateThanBefore }?.facts[FindingFact.delta]
        }

        #expect(delta([otherFormat]) == nil)
        #expect(delta([otherFormat, sameFormat]) == 8)
        #expect(aboveExpected(today, previous: [otherFormat, otherFormat]).isEmpty)
        #expect(!aboveExpected(today, previous: [sameFormat, sameFormat]).isEmpty)
    }

    @Test func evolutionHasNoHeartRateDeltaAcrossFormats() throws {
        func occurrence(_ id: Int64, day: Int, _ blocks: [WorkoutBlock]) -> WorkoutOccurrence {
            WorkoutOccurrence(activityId: id, day: Day(year: 2026, month: 10, day: day), blocks: blocks)
        }
        let current = occurrence(2, day: 20, blocks([400, 400, 400], rest: 60, heartRate: 150))
        let otherFormat = try #require(compare(current: current, previous: [occurrence(1, day: 10, blocks([1_500, 1_500], rest: 180))]))
        let sameFormat = try #require(compare(current: current, previous: [occurrence(1, day: 10, blocks([400, 400, 400], rest: 60))]))

        #expect(otherFormat.activeHeartRateDelta == nil)
        #expect(sameFormat.activeHeartRateDelta == -10)
    }
}
