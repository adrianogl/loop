import FITReader
import Foundation
import Storage
import Testing
@testable import WorkoutAnalysis

@Suite struct BlockWorkTests {
    private struct Part {
        var intensity: StepIntensity
        var meters: Double
        var pace: Double
        var heartRate: Int
        var peak: Int
        var slowEnd: Double = 0
    }

    private let parts = [
        Part(intensity: .warmup, meters: 3_000, pace: 295, heartRate: 140, peak: 150),
        Part(intensity: .active, meters: 3_000, pace: 247, heartRate: 166, peak: 172),
        Part(intensity: .rest, meters: 100, pace: 600, heartRate: 140, peak: 150),
        Part(intensity: .active, meters: 2_000, pace: 248, heartRate: 168, peak: 174),
        Part(intensity: .rest, meters: 100, pace: 600, heartRate: 142, peak: 150),
        Part(intensity: .active, meters: 1_000, pace: 244, heartRate: 170, peak: 176),
    ]

    private func steps(name: String) -> [PrescribedStep] {
        parts.enumerated().map { index, part in
            let target: StepTarget = part.intensity == .active ? .speed(low: 1_000 / 250, high: 1_000 / 244) : .open
            let duration: StepDuration = part.intensity == .rest ? .time(seconds: 60) : .distance(meters: part.meters)
            return PrescribedStep(index: index, intensity: part.intensity, duration: duration, target: target)
        }
    }

    private func session(_ parts: [Part], name: String = "Limiar qua 09/12") -> (ActivityRecord, [FITSample]) {
        var laps: [LapSummary] = []
        var samples: [FITSample] = []
        var t = 0.0
        var distance = 0.0
        for (index, part) in parts.enumerated() {
            let seconds = part.meters * part.pace / 1_000
            laps.append(LapSummary(
                stepIndex: index, intensity: part.intensity, startOffset: t, timerSeconds: seconds, distance: part.meters,
                avgSpeed: part.meters / seconds, avgHeartRate: part.heartRate, maxHeartRate: part.peak
            ))
            for second in 0..<Int(seconds) {
                let late = Double(second) > seconds * 2 / 3
                let speed = 1_000 / (part.pace + (late ? part.slowEnd : 0))
                samples.append(FITSample(t: t + Double(second), heartRate: part.heartRate, speed: speed, distance: distance + Double(second) * part.meters / seconds))
            }
            t += seconds
            distance += part.meters
        }
        let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps(name: name)), laps: laps)
        let record = ActivityRecord(
            activityId: 1, typeKey: "running", name: name, start: .now, distance: distance, duration: t,
            workoutName: name, structureData: try? JSONEncoder().encode(structure)
        )
        return (record, samples)
    }

    @Test func thresholdBlocksGivePaceAndHeartRateOfTheWork() throws {
        let (record, _) = session(parts)
        let work = try #require(blockWork(record))

        #expect(work.active.count == 3)
        #expect(work.meters == 6_000)
        #expect(work.prescribedMeters == 6_000)
        #expect(abs(work.paceSeconds - (3 * 247 + 2 * 248 + 244) / 6.0) < 0.01)
        let heartRate = try #require(work.heartRate)
        #expect(abs(heartRate - (166 * 741 + 168 * 496 + 170 * 244) / 1_481.0) < 0.01)
    }

    @Test func continuousRunHasNoBlockWork() {
        let easy = [Part(intensity: .active, meters: 8_000, pace: 330, heartRate: 140, peak: 150)]
        let (record, _) = session(easy, name: "Rodagem ter 08/12")

        #expect(blockWork(record) == nil)
    }

    @Test func longRunWithRacePaceBlocksStaysContinuous() {
        let (long, _) = session(parts, name: "Longão 24 km sáb 12/12")
        let (easy, _) = session(parts, name: "Rodagem 8 km com strides")

        #expect(blockWork(long) == nil)
        #expect(blockWork(easy) == nil)
    }

    @Test func lastBlockFadeComparesTheEndOfTheLastBlockWithItsStart() throws {
        var fading = parts
        fading[5].slowEnd = 12
        let (record, samples) = session(fading)
        let work = try #require(blockWork(record))
        let fade = try #require(lastBlockFade(work.blocks, samples: samples))

        #expect(abs(fade - 12) < 0.5)
        let (steadyRecord, steadySamples) = session(parts)
        let steady = try #require(blockWork(steadyRecord))
        #expect(abs(lastBlockFade(steady.blocks, samples: steadySamples) ?? 99) < 0.5)
    }
}
