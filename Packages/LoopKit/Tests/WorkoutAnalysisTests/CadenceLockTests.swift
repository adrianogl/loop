import FITReader
import Foundation
import Storage
import Testing
@testable import WorkoutAnalysis

private let repSeconds = 100.0
private let restSeconds = 60.0

private func reps(_ heartRates: [@Sendable (Double) -> Int], name: String = "VO2 400 m") throws -> (record: ActivityRecord, blocks: [WorkoutBlock], samples: [FITSample]) {
    var steps: [PrescribedStep] = []
    var laps: [LapSummary] = []
    var samples: [FITSample] = []
    var offset = 0.0
    var distance = 0.0
    func add(_ intensity: StepIntensity, seconds: Double, meters: Double, heartRate: (Double) -> Int) {
        let index = steps.count
        steps.append(PrescribedStep(index: index, intensity: intensity, duration: meters > 0 ? .distance(meters: meters) : .time(seconds: seconds), target: .open))
        laps.append(LapSummary(stepIndex: index, intensity: intensity, startOffset: offset, timerSeconds: seconds, distance: meters))
        for second in stride(from: 0, to: seconds, by: 5) {
            distance += meters / seconds * 5
            samples.append(FITSample(t: offset + second, heartRate: heartRate(second), distance: distance, cadence: meters > 0 ? 180 : nil))
        }
        offset += seconds
    }
    for (index, heartRate) in heartRates.enumerated() {
        if index > 0 { add(.rest, seconds: restSeconds, meters: 0) { _ in 130 } }
        add(.active, seconds: repSeconds, meters: 400, heartRate: heartRate)
    }
    let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps), laps: laps)
    let record = ActivityRecord(activityId: 1, typeKey: "running", name: name, structureData: try JSONEncoder().encode(structure))
    return (record, buildBlocks(structure, zones: nil), samples)
}

private let steady: @Sendable (Double) -> Int = { second in second < 40 ? 130 + Int(second / 2) : 160 }
private let locked: @Sendable (Double) -> Int = { second in second < 40 ? 130 + Int(second / 2) : 181 }

@Suite struct CadenceLockTests {
    @Test func stretchLockedToTheCadenceLeavesTheMaximum() throws {
        let run = try reps([steady, locked, steady])

        #expect(sustainedMaxHeartRate(run.samples) == 181)
        #expect(sustainedMaxHeartRate(run.record, samples: run.samples) == 160)
    }

    @Test func onlyTheLockedStretchIsDropped() throws {
        let run = try reps([steady, locked, steady])
        let cleaned = withoutCadenceLock(run.samples, blocks: run.blocks)

        #expect(cleaned.count == run.samples.count)
        #expect(cleaned.filter { $0.heartRate == nil }.map(\.t) == stride(from: 200.0, to: 260, by: 5).map { $0 })
        #expect(cleaned.filter { $0.heartRate != nil } == run.samples.filter { $0.heartRate != 181 })
    }

    @Test func highHeartRateInEveryRepIsReal() throws {
        let run = try reps([locked, locked, locked])

        #expect(sustainedMaxHeartRate(run.record, samples: run.samples) == 181)
    }

    @Test func heartRateFarFromTheCadenceIsKept() throws {
        let run = try reps([steady, { second in second < 40 ? 150 : 190 }, steady])

        #expect(sustainedMaxHeartRate(run.record, samples: run.samples) == 190)
    }

    @Test func gradualRiseUpToTheCadenceIsKept() throws {
        let gradual: @Sendable (Double) -> Int = { second in min(181, 145 + Int(second / 5) * 3) }
        let run = try reps([steady, gradual, steady])

        #expect(sustainedMaxHeartRate(run.record, samples: run.samples) == 181)
    }

    @Test func realRiseThatOnlyCrossesTheCadenceIsKept() throws {
        let crossing: @Sendable (Double) -> Int = { second in second < 10 ? 150 : second < 40 ? 181 : 190 }
        let run = try reps([steady, crossing, steady])

        #expect(sustainedMaxHeartRate(run.record, samples: run.samples) == 190)
    }

    @Test func shortCoincidenceIsKept() throws {
        let short: @Sendable (Double) -> Int = { second in (40..<55).contains(second) ? 181 : 155 }
        let run = try reps([steady, short, steady])

        #expect(sustainedMaxHeartRate(run.record, samples: run.samples) == 181)
    }

    @Test func singleBlockHasNoNeighborToCompare() throws {
        let run = try reps([locked])

        #expect(sustainedMaxHeartRate(run.record, samples: run.samples) == 181)
    }

    @Test func thresholdEstimateIgnoresTheLockedStretch() throws {
        let run = try reps([steady, steady, locked, steady])

        #expect(estimateThresholdHeartRate(blocks: run.blocks, samples: run.samples) == 160)
    }
}
