import FITReader
import Foundation
import WorkoutAnalysis
@testable import loop

enum StretchDetailFixtures {
    static let easy = WorkoutPageFixtures.continuous([297, 310, 297, 290, 295, 292, 294, 292, 290, 295], target: SyntheticRun.pace(290, 304), heartRate: 140)
    static let threshold = SyntheticRun(
        steps: [
            SyntheticRun.step(0, .warmup, meters: 2_000), SyntheticRun.step(1, .active, meters: 1_000, target: SyntheticRun.pace(250, 256)), SyntheticRun.rest(2, seconds: 60),
            SyntheticRun.repeats(3, from: 1, count: 6), SyntheticRun.step(4, .cooldown, meters: 2_000),
        ],
        segments: [SyntheticRun.Segment(step: 0, intensity: .warmup, meters: 2_000, seconds: 640, heartRateFrom: 125, heartRateTo: 139)]
            + [252.0, 251, 254, 240, 255, 260].flatMap { pace in
                [
                    SyntheticRun.Segment(step: 1, intensity: .active, meters: 1_000, seconds: pace, heartRateFrom: 152, heartRateTo: 174),
                    SyntheticRun.Segment(step: 2, intensity: .rest, meters: 10, seconds: 60, heartRateFrom: 174, heartRateTo: 150),
                ]
            }
            + [SyntheticRun.Segment(step: 4, intensity: .cooldown, meters: 2_000, seconds: 650, heartRateFrom: 145, heartRateTo: 139)]
    )

    static let strongFinish = parts([(6, 300, 290, 310, 140), (4, 285, 255, 265, 160)])
    static let progressive = parts([(2, 255, 250, 260, 160), (2, 235, 245, 249, 165), (2, 247, 238, 242, 170)], restSeconds: 60)

    private static func parts(_ parts: [(kilometers: Int, pace: Double, fast: Double, slow: Double, heartRate: Double)], restSeconds: Double? = nil) -> SyntheticRun {
        var steps: [PrescribedStep] = []
        var segments: [SyntheticRun.Segment] = []
        for (index, part) in parts.enumerated() {
            let meters = Double(part.kilometers) * 1_000
            segments.append(SyntheticRun.Segment(
                step: steps.count, intensity: .active, meters: meters, seconds: part.pace * Double(part.kilometers), heartRateFrom: part.heartRate, heartRateTo: part.heartRate
            ))
            steps.append(SyntheticRun.step(steps.count, .active, meters: meters, target: SyntheticRun.pace(part.fast, part.slow)))
            guard let restSeconds, index + 1 < parts.count else { continue }
            segments.append(SyntheticRun.Segment(step: steps.count, intensity: .rest, meters: 10, seconds: restSeconds, heartRateFrom: part.heartRate, heartRateTo: 130))
            steps.append(SyntheticRun.rest(steps.count, seconds: restSeconds))
        }
        return SyntheticRun(steps: steps, segments: segments)
    }

    static func samples(_ run: SyntheticRun) -> [FITSample] {
        run.samples.map { sample in
            var sample = sample
            let meters = sample.distance ?? 0
            let speed = sample.speed ?? 0
            sample.speed = speed > 1 ? speed * (1 + sin(meters / 160) * 0.02) : speed
            sample.cadence = speed > 1 ? 120 + speed * 16 : nil
            sample.stanceTime = speed > 1 ? 330 - speed * 28 : nil
            sample.altitude = 700 + (meters > 1_000 ? min(meters - 1_000, 1_000) * 0.033 : 0)
            return sample
        }
    }

    static func sections(_ run: SyntheticRun, name: String) -> [WorkoutSection] {
        let blocks = buildBlocks(run.structure, zones: SyntheticRun.zones)
        let samples = samples(run)
        return WorkoutSectionBuilder.sections(
            blocks, kilometers: kilometerSplits(of: blocks, samples: samples, zones: SyntheticRun.zones), workoutName: name, samples: samples
        )
    }
}
