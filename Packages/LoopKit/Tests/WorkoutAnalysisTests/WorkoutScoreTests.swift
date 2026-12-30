import FITReader
import Testing
import LoopCore
@testable import WorkoutAnalysis

private let zones = HeartRateZones(floors: [100, 120, 140, 160, 175], maxHeartRate: 190)

private func block(
    _ kind: BlockKind,
    step: PrescribedStep?,
    status: BlockStatus,
    seconds: Double = 200,
    distance: Double = 800,
    heartRate: Int? = 170
) -> WorkoutBlock {
    WorkoutBlock(
        kind: kind,
        ordinal: 1,
        label: "b",
        prescribed: step,
        laps: [],
        seconds: seconds,
        distance: distance,
        avgSpeed: seconds > 0 ? distance / seconds : nil,
        avgHeartRate: heartRate,
        maxHeartRate: nil,
        dominantZone: nil,
        status: status
    )
}

private let sprintStep = PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 800), target: .speed(low: 3.8, high: 4.2))
private let warmupStep = PrescribedStep(index: 0, intensity: .warmup, duration: .time(seconds: 600), target: .open)
private let recoveryStep = PrescribedStep(index: 2, intensity: .recovery, duration: .time(seconds: 120), target: .open)

private func intervalBlocks(sprintHeartRate: Int = 170, recoveryHeartRate: Int = 150) -> [WorkoutBlock] {
    var result = [block(.warmup, step: warmupStep, status: .noTarget, seconds: 600, distance: 1800, heartRate: 130)]
    for _ in 0..<6 {
        result.append(block(.active, step: sprintStep, status: .inTarget, heartRate: sprintHeartRate))
        result.append(block(.recovery, step: recoveryStep, status: .noTarget, seconds: 120, distance: 250, heartRate: recoveryHeartRate))
    }
    return result
}

private func occurrences(_ blocks: [WorkoutBlock], count: Int) -> [WorkoutOccurrence] {
    (0..<count).map { WorkoutOccurrence(activityId: Int64($0), day: Day(year: 2026, month: 1, day: $0 + 1), blocks: blocks) }
}

private func item(_ score: WorkoutScore?, _ part: ScorePart) -> ScoreItem? {
    score?.items.first { $0.part == part }
}

@Test func perfectIntervalAtParScoresAboutEightySeven() {
    let blocks = intervalBlocks()
    let score = scoreWorkout(blocks: blocks, zones: zones, previous: occurrences(blocks, count: 3))

    #expect(score?.value == 88)
    #expect(item(score, .execution) == ScoreItem(part: .execution, points: 50, maximum: 50, reason: nil))
    #expect(item(score, .intent) == ScoreItem(part: .intent, points: 25, maximum: 25, reason: nil))
    #expect(item(score, .cost) == ScoreItem(part: .cost, points: 12.5, maximum: 25, reason: nil))
}

@Test func fivePercentMoreEfficientMaxesCost() {
    let reference = intervalBlocks(sprintHeartRate: 170)
    let better = intervalBlocks(sprintHeartRate: 160)
    let score = scoreWorkout(blocks: better, zones: zones, previous: occurrences(reference, count: 3))

    #expect(item(score, .cost) == ScoreItem(part: .cost, points: 25, maximum: 25, reason: .moreEfficient))
}

@Test func fivePercentLessEfficientZeroesCost() {
    let reference = intervalBlocks(sprintHeartRate: 170)
    let worse = intervalBlocks(sprintHeartRate: 179)
    let score = scoreWorkout(blocks: worse, zones: zones, previous: occurrences(reference, count: 3))

    #expect(item(score, .cost) == ScoreItem(part: .cost, points: 0, maximum: 25, reason: .lessEfficient))
}

@Test func incompleteBlockCreditsExecutedFraction() {
    let step = PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 2000), target: .speed(low: 3.8, high: 4.2))
    let blocks = [block(.active, step: step, status: .incomplete, seconds: 250, distance: 1000, heartRate: 170)]
    let score = scoreWorkout(blocks: blocks, zones: zones, previous: [])

    #expect(item(score, .execution) == ScoreItem(part: .execution, points: 25, maximum: 50, reason: .incompleteStep))
}

@Test func notExecutedBlockCountsZero() {
    var blocks = intervalBlocks()
    blocks.append(block(.active, step: sprintStep, status: .notExecuted, seconds: 0, distance: 0, heartRate: nil))
    let score = scoreWorkout(blocks: blocks, zones: zones, previous: [])

    #expect(item(score, .execution)?.reason == .notExecuted)
    #expect(item(score, .execution)?.points == 50.0 * 6 / 7)
}

@Test func easyRunTooHardLosesIntent() {
    let step = PrescribedStep(index: 0, intensity: .active, duration: .time(seconds: 1800), target: .heartRateZone(2))
    let blocks = [block(.active, step: step, status: .aboveTarget, seconds: 1800, distance: 5000, heartRate: 165)]
    let score = scoreWorkout(blocks: blocks, zones: zones, previous: [])

    #expect((item(score, .intent)?.points ?? 25) < 25)
    #expect(item(score, .intent)?.reason == .easyTooHard)
}

@Test func paceBlockTooEasyLosesIntent() {
    let blocks = intervalBlocks(sprintHeartRate: 110)
    let score = scoreWorkout(blocks: blocks, zones: zones, previous: [])

    #expect(item(score, .intent)?.reason == .hardTooEasy)
    #expect(abs((item(score, .intent)?.points ?? 0) - 25.0 / 5) < 1e-9)
}

@Test func heartRateTargetMissedLosesIntent() {
    let step = PrescribedStep(index: 0, intensity: .active, duration: .time(seconds: 1200), target: .heartRateZone(4))
    let blocks = [block(.active, step: step, status: .belowTarget, seconds: 1200, distance: 4000, heartRate: 150)]
    let score = scoreWorkout(blocks: blocks, zones: zones, previous: [])

    #expect(item(score, .intent)?.points == 0)
    #expect(item(score, .intent)?.reason == .heartRateTargetMissed)
}

@Test func recoveryIsIgnoredForIntent() {
    let calm = scoreWorkout(blocks: intervalBlocks(recoveryHeartRate: 120), zones: zones, previous: [])
    let hot = scoreWorkout(blocks: intervalBlocks(recoveryHeartRate: 168), zones: zones, previous: [])

    #expect(item(calm, .intent) == item(hot, .intent))
    #expect(item(hot, .intent)?.points == 25)
}

@Test func freeRunScoresOnlyCost() {
    let blocks = [block(.active, step: nil, status: .noTarget, seconds: 1800, distance: 6000, heartRate: 150)]
    let score = scoreWorkout(blocks: blocks, zones: zones, previous: occurrences(blocks, count: 2))

    #expect(item(score, .execution) == ScoreItem(part: .execution, points: 0, maximum: 0, reason: .noPrescription))
    #expect(item(score, .intent) == ScoreItem(part: .intent, points: 0, maximum: 0, reason: .noPrescription))
    #expect(score?.value == 50)
}

@Test func noHeartRateScoresOnlyExecution() {
    let blocks = intervalBlocks().map { block -> WorkoutBlock in
        var copy = block
        copy.avgHeartRate = nil
        return copy
    }
    let score = scoreWorkout(blocks: blocks, zones: zones, previous: occurrences(blocks, count: 2))

    #expect(item(score, .intent) == ScoreItem(part: .intent, points: 0, maximum: 0, reason: .noHeartRate))
    #expect(item(score, .cost) == ScoreItem(part: .cost, points: 0, maximum: 0, reason: .noHeartRate))
    #expect(score?.value == 95)
}

@Test func noZonesDropsIntent() {
    let blocks = intervalBlocks()
    let score = scoreWorkout(blocks: blocks, zones: nil, previous: occurrences(blocks, count: 2))

    #expect(item(score, .intent) == ScoreItem(part: .intent, points: 0, maximum: 0, reason: .noZones))
    #expect(score?.value == 83)
}

@Test func noHistoryDropsCost() {
    let score = scoreWorkout(blocks: intervalBlocks(), zones: zones, previous: [])

    #expect(item(score, .cost) == ScoreItem(part: .cost, points: 0, maximum: 0, reason: .noHistory))
    #expect(score?.value == 95)
}

@Test func freeRunMuchMoreEfficientStopsAtNinetyFive() {
    let current = [block(.active, step: nil, status: .noTarget, seconds: 1800, distance: 6000, heartRate: 140)]
    let earlier = [block(.active, step: nil, status: .noTarget, seconds: 1800, distance: 6000, heartRate: 160)]
    let score = scoreWorkout(blocks: current, zones: zones, previous: occurrences(earlier, count: 2))

    #expect(item(score, .cost)?.points == 25)
    #expect(score?.value == 95)
}

@Test func onlyAllThreePartsReachOneHundred() {
    let score = scoreWorkout(blocks: intervalBlocks(sprintHeartRate: 160), zones: zones, previous: occurrences(intervalBlocks(sprintHeartRate: 170), count: 3))

    #expect(score?.items.allSatisfy { $0.maximum > 0 } == true)
    #expect(score?.value == 100)
}

@Test func emptyBlocksHaveNoScore() {
    #expect(scoreWorkout(blocks: [], zones: zones, previous: []) == nil)
}

@Test func zeroReferenceEfficiencyDropsCostWithoutTrapping() {
    let flat = intervalBlocks().map { block -> WorkoutBlock in
        var copy = block
        copy.distance = 0
        copy.avgSpeed = 0
        return copy
    }
    let score = scoreWorkout(blocks: intervalBlocks(), zones: zones, previous: occurrences(flat, count: 3))

    #expect(item(score, .cost) == ScoreItem(part: .cost, points: 0, maximum: 0, reason: .noHistory))
    #expect(score?.value == 95)
}

@Test func unevaluableWorkoutHasNoScore() {
    let openStep = PrescribedStep(index: 0, intensity: .active, duration: .open, target: .open)
    let blocks = [block(.active, step: openStep, status: .noTarget, seconds: 600, distance: 2000, heartRate: 150)]

    #expect(scoreWorkout(blocks: blocks, zones: nil, previous: []) == nil)
}

@Suite struct BlockRoleScoreTests {
    private let mainStep = PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 1000), target: .speed(low: 4.0, high: 4.2))
    private let strideStep = PrescribedStep(index: 3, intensity: .active, duration: .distance(meters: 200), target: .speed(low: 4.8, high: 5.2))

    private func session(mainStatus: BlockStatus = .inTarget, strideStatus: BlockStatus = .inTarget, warmupHeartRate: Int = 130) -> [WorkoutBlock] {
        var result = [block(.warmup, step: warmupStep, status: .noTarget, seconds: 900, distance: 3000, heartRate: warmupHeartRate)]
        for _ in 0..<3 {
            result.append(block(.active, step: mainStep, status: mainStatus, seconds: 245, distance: 1000, heartRate: 170))
            result.append(block(.recovery, step: recoveryStep, status: .noTarget, seconds: 120, distance: 250, heartRate: 140))
        }
        for _ in 0..<3 {
            result.append(block(.active, step: strideStep, status: strideStatus, seconds: 40, distance: 200, heartRate: 125))
        }
        return result
    }

    @Test func shortBlocksDoNotCountInExecution() {
        let score = scoreWorkout(blocks: session(strideStatus: .slower), zones: zones, previous: [])

        #expect(item(score, .execution)?.points == 50)
    }

    @Test func shortBlockNotRunStillCounts() {
        let score = scoreWorkout(blocks: session(strideStatus: .notExecuted), zones: zones, previous: [])

        #expect((item(score, .execution)?.points ?? 50) < 50)
        #expect(item(score, .execution)?.reason == .notExecuted)
    }

    @Test func missedShortBlockWeighsLikeItsRepeats() {
        var blocks = session()
        blocks[blocks.count - 1].status = .notExecuted
        let score = scoreWorkout(blocks: blocks, zones: zones, previous: [])

        #expect(abs((item(score, .execution)?.points ?? 0) - 50 * 735 / 775) < 1e-9)
    }

    @Test func shortBlocksAreNotJudgedByHeartRate() {
        let score = scoreWorkout(blocks: session(), zones: zones, previous: [])

        #expect(item(score, .intent)?.points == 25)
    }

    @Test func warmupWeighsHalfItsTime() {
        let score = scoreWorkout(blocks: session(warmupHeartRate: 150), zones: zones, previous: [])

        #expect(abs((item(score, .intent)?.points ?? 0) - 25 * 735 / (735 + 450)) < 1e-9)
    }

    @Test func slightlyFasterKeepsFullCredit() {
        var blocks = session(mainStatus: .faster)
        for index in blocks.indices where blocks[index].kind == .active && blocks[index].distance == 1000 {
            blocks[index].avgSpeed = 4.2 * 1.02
        }
        let score = scoreWorkout(blocks: blocks, zones: zones, previous: [])

        #expect(item(score, .execution)?.points == 50)
    }

    @Test func muchFasterLosesCredit() {
        var blocks = session(mainStatus: .faster)
        for index in blocks.indices where blocks[index].kind == .active && blocks[index].distance == 1000 {
            blocks[index].avgSpeed = 4.2 * 1.065
        }
        let score = scoreWorkout(blocks: blocks, zones: zones, previous: [])

        #expect(abs((item(score, .execution)?.points ?? 0) - 25) < 1e-6)
        #expect(item(score, .execution)?.reason == .blocksOffTarget)
    }

    @Test func dayIsOnTargetByMainKilometers() {
        let blocks = session(strideStatus: .slower)
        let target = blockTarget(blocks)

        #expect(target?.total == 3)
        #expect(target?.onTarget == 3)
        #expect(!blocksOffTarget(onTarget: target?.onTarget, total: target?.total, onTargetMeters: target?.onTargetMeters, meters: target?.meters))
    }

    @Test func dayIsOffTargetBelowNinetyPercentOfMainKilometers() {
        var blocks = session()
        blocks[1].status = .slower
        let target = blockTarget(blocks)

        #expect(target?.onTarget == 2)
        #expect(blocksOffTarget(onTarget: target?.onTarget, total: target?.total, onTargetMeters: target?.onTargetMeters, meters: target?.meters))
    }

    @Test func stridesAfterAnEasyRunAreMinor() {
        let easyStep = PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 8000), target: .speed(low: 3.2, high: 3.5))
        let stride = PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 100), target: .speed(low: 5.5, high: 6.0))
        let blocks = [
            block(.active, step: easyStep, status: .inTarget, seconds: 2400, distance: 8000, heartRate: 140),
            block(.active, step: stride, status: .slower, seconds: 22, distance: 100, heartRate: 140),
        ]

        #expect(blockTarget(blocks)?.total == 1)
        #expect(blockTarget(blocks)?.onTarget == 1)
    }

    private let longEasyStep = PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 16000), target: .speed(low: 3.0, high: 3.3))

    private func fastFinish(finishStatus: BlockStatus) -> [WorkoutBlock] {
        let finish = PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 2000), target: .speed(low: 3.6, high: 3.8))
        return [
            block(.active, step: longEasyStep, status: .inTarget, seconds: 5100, distance: 16000, heartRate: 145),
            block(.active, step: finish, status: finishStatus, seconds: 600, distance: 2000, heartRate: 160),
        ]
    }

    @Test func fastFinishCountsInExecution() {
        let onTarget = scoreWorkout(blocks: fastFinish(finishStatus: .inTarget), zones: zones, previous: [])
        let offTarget = scoreWorkout(blocks: fastFinish(finishStatus: .slower), zones: zones, previous: [])

        #expect(item(onTarget, .execution)?.points == 50)
        #expect((item(offTarget, .execution)?.points ?? 50) < 50)
        #expect(blockTarget(fastFinish(finishStatus: .slower))?.total == 2)
    }

    @Test func progressiveStepsCountInExecution() {
        var blocks = [block(.active, step: longEasyStep, status: .inTarget, seconds: 5100, distance: 16000, heartRate: 145)]
        for index in 1...4 {
            let high = 3.3 + 0.1 * Double(index)
            let step = PrescribedStep(index: index, intensity: .active, duration: .distance(meters: 1000), target: .speed(low: high - 0.1, high: high))
            blocks.append(block(.active, step: step, status: .slower, seconds: 300, distance: 1000, heartRate: 160))
        }
        let score = scoreWorkout(blocks: blocks, zones: zones, previous: [])

        #expect(blockTarget(blocks)?.total == 5)
        #expect((item(score, .execution)?.points ?? 50) < 50)
    }
}

@Suite struct BlockRoleTimedTests {
    @Test func timedRepsNotRunKeepTheDayOffTarget() {
        let timed = PrescribedStep(index: 1, intensity: .active, duration: .time(seconds: 180), target: .speed(low: 4.4, high: 4.6))
        let done = (0..<3).map { _ in block(.active, step: timed, status: .inTarget, seconds: 180, distance: 810, heartRate: 170) }
        let missed = (0..<2).map { _ in block(.active, step: timed, status: .notExecuted, seconds: 0, distance: 0, heartRate: nil) }
        let target = blockTarget(done + missed)

        #expect(target?.total == 5)
        #expect(blocksOffTarget(onTarget: target?.onTarget, total: target?.total, onTargetMeters: target?.onTargetMeters, meters: target?.meters))
    }

    @Test func openRepNotRunIsNeverMinor() {
        let open = PrescribedStep(index: 1, intensity: .active, duration: .time(seconds: 180), target: .heartRateZone(4))
        let blocks = [
            block(.active, step: open, status: .inTarget, seconds: 180, distance: 800, heartRate: 165),
            block(.active, step: open, status: .notExecuted, seconds: 0, distance: 0, heartRate: nil),
        ]

        #expect(blockTarget(blocks)?.total == 2)
    }
}
