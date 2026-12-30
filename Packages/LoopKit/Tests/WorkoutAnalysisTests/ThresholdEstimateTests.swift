import FITReader
import Foundation
import Storage
import Testing
@testable import WorkoutAnalysis

private struct Segment: Sendable {
    let intensity: StepIntensity
    let seconds: Double
    let meters: Double
    let heartRate: @Sendable (Double) -> Int
}

private func record(name: String, segments: [Segment]) throws -> ActivityRecord {
    var steps: [PrescribedStep] = []
    var laps: [LapSummary] = []
    var offset = 0.0
    for (index, segment) in segments.enumerated() {
        let duration: StepDuration = segment.meters > 0 ? .distance(meters: segment.meters) : .time(seconds: segment.seconds)
        let target: StepTarget = segment.intensity == .active ? .speed(low: 3.2, high: 3.5) : .open
        steps.append(PrescribedStep(index: index, intensity: segment.intensity, duration: duration, target: target))
        laps.append(LapSummary(
            stepIndex: index, intensity: segment.intensity, trigger: "distance", startOffset: offset,
            timerSeconds: segment.seconds, distance: segment.meters, avgSpeed: segment.meters > 0 ? segment.meters / segment.seconds : nil
        ))
        offset += segment.seconds
    }
    let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps), laps: laps)
    return ActivityRecord(
        activityId: 1, typeKey: "running", name: name, distance: segments.reduce(0) { $0 + $1.meters },
        structureData: try JSONEncoder().encode(structure)
    )
}

private func samples(_ segments: [Segment], stall: ClosedRange<Double>? = nil) -> [FITSample] {
    var result: [FITSample] = []
    var start = 0.0
    var distance = 0.0
    for segment in segments {
        let speed = segment.meters / segment.seconds
        for second in 0..<Int(segment.seconds) {
            let t = start + Double(second)
            if stall?.contains(t) != true { distance += speed }
            result.append(FITSample(t: t, heartRate: segment.heartRate(Double(second)), distance: distance))
        }
        start += segment.seconds
    }
    return result
}

private let warmup = Segment(intensity: .warmup, seconds: 900, meters: 3_000) { _ in 140 }
private let rest = Segment(intensity: .rest, seconds: 60, meters: 0) { _ in 130 }

private func fractioned(rest: Segment = rest) -> [Segment] {
    let blocks = (0..<4).map { index in
        Segment(intensity: .active, seconds: 300, meters: 1_000) { second in second < 60 ? 150 : 160 + index }
    }
    return [warmup, blocks[0], rest, blocks[1], rest, blocks[2], rest, blocks[3]]
}

private let continuous = [warmup, Segment(intensity: .active, seconds: 1_200, meters: 4_000) { second in second < 600 ? 160 : 168 }]

@Suite struct ThresholdEstimateTests {
    @Test func fractionedUsesTheLastThreeBlocksWithoutTheirFirstMinute() throws {
        let segments = fractioned()

        let estimate = estimateThresholdHeartRate(
            try record(name: "Limiar 4 × 1 km", segments: segments), samples: samples(segments)
        )

        #expect(estimate == 162)
    }

    @Test func continuousUsesTheSecondHalfOfTheBlock() throws {
        let estimate = estimateThresholdHeartRate(
            try record(name: "Limiar 4 km", segments: continuous), samples: samples(continuous)
        )

        #expect(estimate == 168)
    }

    @Test func marathonPaceGivesNoEstimate() throws {
        let estimate = estimateThresholdHeartRate(
            try record(name: "Ritmo de maratona 4 km", segments: continuous), samples: samples(continuous)
        )

        #expect(estimate == nil)
    }

    @Test(arguments: ["Ritmo específico 4 km", "Ritmo de prova 4 km", "Pace-alvo 4 km"])
    func goalPaceGivesNoEstimate(name: String) throws {
        let segments = fractioned()

        #expect(estimateThresholdHeartRate(try record(name: name, segments: continuous), samples: samples(continuous)) == nil)
        #expect(estimateThresholdHeartRate(try record(name: name, segments: segments), samples: samples(segments)) == nil)
    }

    @Test func pauseLongerThanThirtySecondsInsideTheBlockDiscardsTheRun() throws {
        let run = try record(name: "Limiar 4 km", segments: continuous)

        #expect(estimateThresholdHeartRate(run, samples: samples(continuous, stall: 1_400...1_440)) == nil)
        #expect(estimateThresholdHeartRate(run, samples: samples(continuous, stall: 1_400...1_420)) == 168)
    }

    @Test func shortContinuousBlockAndLongRestsGiveNoEstimate() throws {
        let short = [warmup, Segment(intensity: .active, seconds: 720, meters: 2_400) { _ in 166 }]
        let longRest = fractioned(rest: Segment(intensity: .rest, seconds: 180, meters: 0) { _ in 130 })

        #expect(estimateThresholdHeartRate(try record(name: "Limiar", segments: short), samples: samples(short)) == nil)
        #expect(estimateThresholdHeartRate(try record(name: "Limiar", segments: longRest), samples: samples(longRest)) == nil)
    }

    @Test func restPrescribedForTheBlockSizeKeepsTheEstimate() throws {
        let blocks = [600.0, 400, 200].map { total in
            Segment(intensity: .active, seconds: total, meters: total * 5) { second in second < 90 ? 150 : 170 }
        }
        let segments = [
            warmup, blocks[0], Segment(intensity: .rest, seconds: 180, meters: 0) { _ in 120 },
            blocks[1], Segment(intensity: .rest, seconds: 120, meters: 0) { _ in 120 }, blocks[2],
        ]

        let estimate = estimateThresholdHeartRate(
            try record(name: "Limiar 3 + 2 + 1 km", segments: segments), samples: samples(segments)
        )

        #expect(estimate == 170)
    }

    @Test func restIsLimitedByTheBlockBeforeIt() throws {
        func blocks(meters: Double, rest: Double) -> [Segment] {
            let block = Segment(intensity: .active, seconds: meters / 4, meters: meters) { second in second < 90 ? 150 : 166 }
            let pause = Segment(intensity: .rest, seconds: rest, meters: 0) { _ in 120 }
            return [warmup, block, pause, block, pause, block]
        }
        func estimate(meters: Double, rest: Double) throws -> Int? {
            let segments = blocks(meters: meters, rest: rest)
            return estimateThresholdHeartRate(try record(name: "Limiar", segments: segments), samples: samples(segments))
        }

        #expect(try estimate(meters: 1_000, rest: 120) == 166)
        #expect(try estimate(meters: 1_000, rest: 150) == nil)
        #expect(try estimate(meters: 2_000, rest: 180) == 166)
        #expect(try estimate(meters: 2_000, rest: 210) == nil)
        #expect(try estimate(meters: 3_000, rest: 240) == 166)
        #expect(try estimate(meters: 3_000, rest: 270) == nil)
    }

    @Test func pauseInsideAUsedBlockDiscardsTheFractionedRun() throws {
        let segments = fractioned()
        let run = try record(name: "Limiar 4 × 1 km", segments: segments)

        #expect(estimateThresholdHeartRate(run, samples: samples(segments, stall: 1_750...1_790)) == nil)
    }

    @Test func longBlockWithPrescribedRestStillUsesItsSecondHalf() throws {
        let block = Segment(intensity: .active, seconds: 1_200, meters: 4_000) { second in second < 600 ? 160 : 168 }
        let segments = [warmup, block, Segment(intensity: .rest, seconds: 180, meters: 0) { _ in 120 }, block]

        #expect(estimateThresholdHeartRate(try record(name: "Limiar 2 × 4 km", segments: segments), samples: samples(segments)) == 168)
    }

    @Test func vo2WithShortRestsGivesNoEstimate() throws {
        let segments = fractioned()
        for name in ["VO2 4 × 1 km", "VO2 e limiar", "Tiros de 1 km"] {
            #expect(estimateThresholdHeartRate(try record(name: name, segments: segments), samples: samples(segments)) == nil)
        }
    }

    @Test func runThatIsNotThresholdGivesNoEstimate() throws {
        let estimate = estimateThresholdHeartRate(
            try record(name: "Rodagem", segments: [warmup]), samples: samples([warmup])
        )

        #expect(estimate == nil)
    }

    @Test func maxHeartRateIgnoresSpikesShorterThanFiveSeconds() {
        var points = (0..<120).map { FITSample(t: Double($0), heartRate: 170) }
        for second in 20..<24 { points[second].heartRate = 205 }
        for second in 60..<66 { points[second].heartRate = 187 }

        #expect(sustainedMaxHeartRate(points) == 187)
    }

    @Test func maxHeartRateNeedsContinuousSamples() {
        let points = [FITSample(t: 0, heartRate: 190), FITSample(t: 30, heartRate: 190), FITSample(t: 31, heartRate: 160)]

        #expect(sustainedMaxHeartRate(points) == nil)
    }
}
