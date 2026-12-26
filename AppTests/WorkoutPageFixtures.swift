import FITReader
@testable import loop

enum WorkoutPageFixtures {
    private typealias S = SyntheticRun

    static func continuous(_ paces: [Double], target: StepTarget, heartRate: Double = 142) -> SyntheticRun {
        SyntheticRun(
            steps: [S.step(0, .active, meters: Double(paces.count) * 1_000, target: target)],
            segments: paces.enumerated().map { index, pace in
                S.Segment(step: 0, intensity: .active, meters: 1_000, seconds: pace, heartRateFrom: heartRate + Double(index), heartRateTo: heartRate + Double(index))
            }
        )
    }

    static let easy = continuous([296, 300, 298, 297, 299, 300, 301, 296, 298, 297], target: S.pace(290, 305))
    static let long = continuous([276, 290, 292, 291, 293, 292, 294, 293, 291, 294, 295, 293, 294, 312, 314, 318], target: S.pace(288, 296))
    static let free = SyntheticRun(
        steps: [S.step(0, .active, meters: 6_000)],
        segments: [330, 325, 322, 320, 318, 316].map { S.Segment(step: 0, intensity: .active, meters: 1_000, seconds: $0, heartRateFrom: 145, heartRateTo: 145) }
    )
    static let threshold = SyntheticRun(
        steps: [
            S.step(0, .warmup, meters: 2_000), S.step(1, .active, meters: 2_000, target: S.pace(246, 254)), S.rest(2, seconds: 120), S.repeats(3, from: 1, count: 3),
            S.step(4, .cooldown, meters: 1_000),
        ],
        segments: [S.Segment(step: 0, intensity: .warmup, meters: 2_000, seconds: 640, heartRateFrom: 130, heartRateTo: 130)]
            + [250.0, 248, 249].flatMap { pace in
                [
                    S.Segment(step: 1, intensity: .active, meters: 2_000, seconds: pace * 2, heartRateFrom: 164, heartRateTo: 164),
                    S.Segment(step: 2, intensity: .rest, meters: 10, seconds: 120, heartRateFrom: 164, heartRateTo: 130),
                ]
            }
            + [S.Segment(step: 4, intensity: .cooldown, meters: 1_000, seconds: 330, heartRateFrom: 140, heartRateTo: 140)]
    )
    static let missed = DetailedNarrativeFixtures.repeats([224, 226, 231, 234, 239, 243, 246, 248], short: [217, 224, 222])
}
