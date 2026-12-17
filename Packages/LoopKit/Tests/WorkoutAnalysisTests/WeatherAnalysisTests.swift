import FITReader
import Testing
import LoopCore
@testable import WorkoutAnalysis

private let target = PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 10000), target: .speed(low: 3.9, high: 4.1))
private let humid = RunWeather(temperature: 28, dewPoint: 21, radiation: 700)

private func laps(_ paces: [Double], heartRates: [Int]) -> [LapSummary] {
    var offset = 0.0
    return paces.enumerated().map { index, pace in
        defer { offset += pace }
        return LapSummary(stepIndex: 1, intensity: .active, startOffset: offset, timerSeconds: pace, distance: 1000, avgSpeed: 1000 / pace, avgHeartRate: heartRates[index])
    }
}

private func run(
    _ kind: BlockKind = .active,
    speed: Double,
    status: BlockStatus,
    prescribed: PrescribedStep? = target,
    heartRate: Int = 150,
    zone: Int = 2,
    laps: [LapSummary] = []
) -> WorkoutBlock {
    WorkoutBlock(
        kind: kind, ordinal: 1, label: kind == .warmup ? "Aquecimento" : "Bloco 1", prescribed: prescribed, laps: laps,
        seconds: 10000 / speed, distance: 10000, avgSpeed: speed, avgHeartRate: heartRate, maxHeartRate: heartRate + 10,
        dominantZone: zone, status: status
    )
}

@Test func heatDoesNotRescueSlowerBlock() {
    let blocks = rescueWindSlowed([run(speed: 3.75, status: .slower)])

    #expect(blocks[0].status == .slower)
    #expect(assess(blocks, context: AssessmentContext(weather: humid)).negatives.contains { $0.kind == .blockOffTarget })
}

@Test func driftInHeatStaysAttention() {
    let drifting = laps(Array(repeating: 250, count: 6), heartRates: [150, 152, 155, 158, 161, 163])
    let blocks = [run(speed: 4, status: .noTarget, prescribed: nil, laps: drifting)]

    let assessment = assess(blocks, context: AssessmentContext(weather: humid))
    #expect(assessment.attention.contains { $0.kind == .cardiacDrift })
    #expect(!assessment.positives.contains { $0.kind == .cardiacDrift })
}

@Test func warmupZoneLimitIgnoresHeat() {
    let zoneThree = [run(.warmup, speed: 3, status: .noTarget, prescribed: nil, zone: 3)]

    #expect(assess(zoneThree, context: AssessmentContext(weather: humid)).attention.contains { $0.kind == .zoneAboveTarget })
}
