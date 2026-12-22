import FITReader
import Insights
import WorkoutAnalysis

extension SyntheticRun {
    static let paces = TrainerPaces(easy: 297, long: 295, threshold: 248, vo2max: 229, marathon: 270)

    var review: SessionEffortReview? {
        reviewSessionEffort(blocks: buildBlocks(structure, zones: Self.zones), samples: samples, zones: Self.zones) { TrainerZones.zone(forPace: $0, paces: Self.paces) }
    }

    private static func warmup() -> Segment {
        Segment(step: 0, intensity: .warmup, meters: 3_000, seconds: 900, heartRateFrom: 105, heartRateTo: 138)
    }

    static let equalBlocks: SyntheticRun = {
        let blocks = [(253.0, 154.0), (252, 157), (254, 158), (253, 158)].flatMap { pace, heartRate in
            [
                Segment(step: 1, intensity: .active, meters: 200, seconds: pace / 5, heartRateFrom: 140, heartRateTo: heartRate),
                Segment(step: 1, intensity: .active, meters: 1_800, seconds: pace * 1.8, heartRateFrom: heartRate, heartRateTo: heartRate + 6),
                Segment(step: 2, intensity: .rest, meters: 10, seconds: 120, heartRateFrom: heartRate, heartRateTo: 128),
            ]
        }
        return SyntheticRun(
            steps: [step(0, .warmup, meters: 3_000), step(1, .active, meters: 2_000, target: pace(250, 256)), rest(2, seconds: 120), repeats(3, from: 1, count: 4)],
            segments: [warmup()] + blocks
        )
    }()

    static let strongFinish: SyntheticRun = {
        let easy = (0..<14).map { index -> Segment in
            let heartRate = 139 + Double(index) / 3
            let seconds = Double(296 + (index % 3) * 2)
            return Segment(step: 0, intensity: .active, meters: 1_000, seconds: seconds, heartRateFrom: index == 0 ? 105 : heartRate, heartRateTo: heartRate)
        }
        let strong = (0..<6).map { index -> Segment in
            let heartRate = Double(148 + index)
            return Segment(step: 1, intensity: .active, meters: 1_000, seconds: Double(276 - index % 2), heartRateFrom: heartRate, heartRateTo: heartRate)
        }
        return SyntheticRun(steps: [step(0, .active, meters: 14_000, target: pace(290, 304)), step(1, .active, meters: 6_000, target: pace(273, 279))], segments: easy + strong)
    }()

    static let shortRepeats: SyntheticRun = {
        let blocks = [226.0, 227, 225, 226, 226, 227, 226, 225, 227, 226, 225, 225].enumerated().flatMap { index, pace -> [Segment] in
            let low = Double(135 + index)
            let high = Double(164 + index)
            return [
                Segment(step: 1, intensity: .active, meters: 400, seconds: pace * 0.4, heartRateFrom: low, heartRateTo: high),
                Segment(step: 2, intensity: .recovery, meters: 100, seconds: 60, heartRateFrom: high, heartRateTo: low),
            ]
        }
        return SyntheticRun(
            steps: [step(0, .warmup, meters: 3_000), step(1, .active, meters: 400, target: pace(222, 230)), step(2, .recovery, meters: 100), repeats(3, from: 1, count: 12)],
            segments: [warmup()] + blocks
        )
    }()
}
