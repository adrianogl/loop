import FITReader
import LoopCore
import Testing
@testable import WorkoutAnalysis

@Suite struct EffortRepsTests {
    private static let zones = HeartRateZones(floors: [0, 142, 150, 159, 170], maxHeartRate: 192)
    private static let hardHeartRate = StepTarget.heartRateBpm(low: 170, high: 192)

    private static func blocks(target: StepTarget, done: Int = 8, seconds: Double = 47, meters: Double = 200, heartRate: Int = 135, duration: StepDuration = .distance(meters: 200)) -> [WorkoutBlock] {
        let steps = [
            PrescribedStep(index: 0, intensity: .warmup, duration: .distance(meters: 3_000), target: .speed(low: 3.289, high: 3.448)),
            PrescribedStep(index: 1, intensity: .active, duration: duration, target: target),
            PrescribedStep(index: 2, intensity: .recovery, duration: .distance(meters: 200), target: .open),
            PrescribedStep(index: 3, intensity: .active, duration: .repeatSteps(fromIndex: 1, count: 8), target: .open),
        ]
        var laps = [LapSummary(stepIndex: 0, intensity: .warmup, startOffset: 0, timerSeconds: 880, distance: 3_000, avgSpeed: 3.4, avgHeartRate: 142)]
        for rep in 0..<done {
            let start = 900 + Double(rep) * 200
            laps.append(LapSummary(stepIndex: 1, intensity: .active, startOffset: start, timerSeconds: seconds, distance: meters, avgSpeed: meters / seconds, avgHeartRate: heartRate))
            laps.append(LapSummary(stepIndex: 2, intensity: .recovery, startOffset: start + seconds, timerSeconds: 140, distance: 200, avgSpeed: 1.4, avgHeartRate: 133))
        }
        return buildBlocks(WorkoutStructure(prescription: WorkoutPrescription(name: "Subidas 6,2 km", steps: steps), laps: laps), zones: zones)
    }

    private static func execution(_ blocks: [WorkoutBlock]) -> ScoreItem? {
        scoreWorkout(blocks: blocks, zones: zones, previous: [])?.items.first { $0.part == .execution }
    }

    @Test(arguments: [hardHeartRate, .open])
    func shortClimbsDoneInFullEarnTheWholeExecution(target: StepTarget) {
        let blocks = Self.blocks(target: target)
        #expect(blocks.filter { $0.kind == .active }.allSatisfy { $0.status == .noTarget })
        #expect(Self.execution(blocks) == ScoreItem(part: .execution, points: 50, maximum: 50, reason: nil))
        #expect(blockTarget(blocks) == nil)
    }

    @Test(arguments: [hardHeartRate, .open])
    func missingClimbsLowerTheExecution(target: StepTarget) {
        let blocks = Self.blocks(target: target, done: 6)
        #expect(Self.execution(blocks) == ScoreItem(part: .execution, points: 37.5, maximum: 50, reason: .notExecuted))
        #expect(blockTarget(blocks) == BlockTarget(onTarget: 6, total: 8, onTargetMeters: 1_200, meters: 1_600))
    }

    @Test(arguments: [hardHeartRate, .open])
    func climbsCutShortEarnTheFractionDone(target: StepTarget) {
        let allShort = Self.execution(Self.blocks(target: target, seconds: 40, meters: 170))
        let stoppedInTheFirst = Self.execution(Self.blocks(target: target, done: 1, seconds: 28, meters: 120))
        #expect(allShort.map { ($0.points * 10).rounded() } == 425)
        #expect(allShort?.maximum == 50)
        #expect(stoppedInTheFirst.map { ($0.points * 100).rounded() } == 375)
        #expect(stoppedInTheFirst?.maximum == 50)
    }

    @Test(arguments: [StepDuration.time(seconds: 480), .distance(meters: 2_000)])
    func longRepeatStoppedEarlyKeepsTheHeartRateTarget(duration: StepDuration) {
        let blocks = Self.blocks(target: Self.hardHeartRate, done: 1, seconds: 60, meters: 200, duration: duration)
        let execution = Self.execution(blocks)
        #expect(effortRepIndices(blocks).isEmpty)
        #expect(execution?.maximum == 50)
        #expect((execution?.points ?? 50) < 2)
    }

    @Test func longRepeatsAreStillJudgedByHeartRate() {
        let blocks = Self.blocks(target: Self.hardHeartRate, seconds: 95)
        #expect(blocks.filter { $0.kind == .active }.allSatisfy { $0.status == .belowTarget })
        #expect(Self.execution(blocks)?.points == 0)
    }

    @Test func shortRepeatsWithPaceKeepThePaceTarget() {
        let blocks = Self.blocks(target: .speed(low: 4.6, high: 5))
        #expect(blocks.filter { $0.kind == .active }.allSatisfy { $0.status == .slower })
        #expect(effortRepIndices(blocks).isEmpty)
    }
}
