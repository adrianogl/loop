import FITReader
import LoopCore

struct SyntheticRun {
    struct Segment {
        let step: Int
        let intensity: StepIntensity
        let meters: Double
        let seconds: Double
        let heartRateFrom: Double
        let heartRateTo: Double
    }

    static let zones = HeartRateZones(floors: [90, 137, 145, 154, 165], maxHeartRate: 185)

    let steps: [PrescribedStep]
    let segments: [Segment]

    var structure: WorkoutStructure {
        var offset = 0.0
        let laps = segments.map { segment in
            defer { offset += segment.seconds }
            return LapSummary(
                stepIndex: segment.step, intensity: segment.intensity, startOffset: offset, timerSeconds: segment.seconds, distance: segment.meters,
                avgSpeed: segment.meters / segment.seconds, avgHeartRate: Int(((segment.heartRateFrom + segment.heartRateTo) / 2).rounded()),
                maxHeartRate: Int(max(segment.heartRateFrom, segment.heartRateTo))
            )
        }
        return WorkoutStructure(prescription: WorkoutPrescription(steps: steps), laps: laps)
    }

    var samples: [FITSample] {
        var result: [FITSample] = []
        var start = 0.0
        var distance = 0.0
        for segment in segments {
            for t in stride(from: 0.0, to: segment.seconds, by: 2) {
                let share = t / segment.seconds
                result.append(FITSample(
                    t: start + t, heartRate: Int((segment.heartRateFrom + (segment.heartRateTo - segment.heartRateFrom) * share).rounded()),
                    speed: segment.meters / segment.seconds, distance: distance + segment.meters * share
                ))
            }
            start += segment.seconds
            distance += segment.meters
        }
        result.append(FITSample(t: start, heartRate: Int(segments.last?.heartRateTo ?? 0), speed: 0, distance: distance))
        return result
    }

    static func pace(_ fast: Double, _ slow: Double) -> StepTarget {
        .speed(low: 1_000 / slow, high: 1_000 / fast)
    }

    static func step(_ index: Int, _ intensity: StepIntensity, meters: Double, target: StepTarget = .open) -> PrescribedStep {
        PrescribedStep(index: index, intensity: intensity, duration: .distance(meters: meters), target: target)
    }

    static func rest(_ index: Int, seconds: Double) -> PrescribedStep {
        PrescribedStep(index: index, intensity: .rest, duration: .time(seconds: seconds), target: .open)
    }

    static func repeats(_ index: Int, from: Int, count: Int) -> PrescribedStep {
        PrescribedStep(index: index, intensity: .active, duration: .repeatSteps(fromIndex: from, count: count), target: .open)
    }
}

extension SyntheticRun {
    static let easyWithStrides: SyntheticRun = {
        let paces: [Double] = [292, 289, 291, 292, 293, 294, 297, 293, 299, 296]
        let easy = paces.enumerated().map { index, pace in
            Segment(step: 0, intensity: .active, meters: 1_000, seconds: pace, heartRateFrom: index == 0 ? 105 : 143 + Double(index), heartRateTo: 144 + Double(index))
        } + [Segment(step: 0, intensity: .active, meters: 400, seconds: 119, heartRateFrom: 152, heartRateTo: 152)]
        let strides = [224.0, 227, 219, 207, 212, 214].flatMap { pace in
            [
                Segment(step: 1, intensity: .active, meters: 100, seconds: pace / 10, heartRateFrom: 135, heartRateTo: 152),
                Segment(step: 2, intensity: .rest, meters: 10, seconds: 60, heartRateFrom: 152, heartRateTo: 135),
            ]
        }
        return SyntheticRun(
            steps: [
                step(0, .active, meters: 10_400, target: pace(290, 304)), step(1, .active, meters: 100, target: pace(220, 226)),
                rest(2, seconds: 60), repeats(3, from: 1, count: 6),
            ],
            segments: easy + strides
        )
    }()

    static let vo2WithStrides: SyntheticRun = {
        let strides = [224.0, 231, 205, 222].flatMap { pace in
            [
                Segment(step: 1, intensity: .active, meters: 100, seconds: pace / 10, heartRateFrom: 130, heartRateTo: 148),
                Segment(step: 2, intensity: .rest, meters: 10, seconds: 60, heartRateFrom: 148, heartRateTo: 130),
            ]
        }
        let repeats = [236.0, 238, 235, 237, 234].flatMap { pace in
            [
                Segment(step: 4, intensity: .active, meters: 1_000, seconds: pace, heartRateFrom: 145, heartRateTo: 174),
                Segment(step: 5, intensity: .recovery, meters: 400, seconds: 150, heartRateFrom: 170, heartRateTo: 138),
            ]
        }
        return SyntheticRun(
            steps: [
                step(0, .warmup, meters: 3_000), step(1, .active, meters: 100, target: pace(220, 226)), rest(2, seconds: 60), Self.repeats(3, from: 1, count: 4),
                step(4, .active, meters: 1_000, target: pace(233, 239)), step(5, .recovery, meters: 400), Self.repeats(6, from: 4, count: 5),
            ],
            segments: [Segment(step: 0, intensity: .warmup, meters: 3_000, seconds: 930, heartRateFrom: 105, heartRateTo: 138)] + strides + repeats
        )
    }()
}
