import FITReader
import LoopCore
import Testing
@testable import WorkoutAnalysis

private struct Part {
    var step: Int
    var intensity: StepIntensity = .active
    var meters: Double
    var pace: Double
    var from: Int?
    var to: Int?
    var stopped: Double = 0
}

private let zones = HeartRateZones(floors: [90, 137, 145, 154, 165], maxHeartRate: 185)

private func target(_ fast: Double, _ slow: Double) -> StepTarget { .speed(low: 1_000 / slow, high: 1_000 / fast) }

private func step(_ index: Int, _ meters: Double, _ target: StepTarget = .open, _ intensity: StepIntensity = .active) -> PrescribedStep {
    PrescribedStep(index: index, intensity: intensity, duration: .distance(meters: meters), target: target)
}

private func rest(_ index: Int) -> PrescribedStep {
    PrescribedStep(index: index, intensity: .rest, duration: .time(seconds: 60), target: .open)
}

private func review(_ steps: [PrescribedStep], _ parts: [Part], planned: Bool = true, zones: HeartRateZones? = zones, zone: Int? = 2) -> SessionEffortReview? {
    var samples: [FITSample] = []
    var laps: [LapSummary] = []
    var t = 0.0
    var distance = 0.0
    for part in parts {
        let seconds = part.pace * part.meters / 1_000
        let start = t
        for offset in stride(from: 0.0, to: seconds, by: 1) {
            let share = offset / seconds
            let heartRate = part.from.map { Int((Double($0) + Double((part.to ?? $0) - $0) * share).rounded()) }
            samples.append(FITSample(t: t + offset, heartRate: heartRate, speed: part.meters / seconds, distance: distance + part.meters * share))
        }
        t += seconds
        distance += part.meters
        if part.stopped > 0 {
            samples += stride(from: 0.0, to: part.stopped, by: 1).map { FITSample(t: t + $0, heartRate: 100, speed: 0, distance: distance) }
            t += part.stopped
        }
        let average = part.from.map { ($0 + (part.to ?? $0)) / 2 }
        laps.append(LapSummary(
            stepIndex: planned ? part.step : nil, intensity: part.intensity, startOffset: start, timerSeconds: seconds, distance: part.meters,
            avgSpeed: part.meters / seconds, avgHeartRate: average, maxHeartRate: part.from.map { max($0, part.to ?? $0) }
        ))
    }
    samples.append(FITSample(t: t, heartRate: samples.last?.heartRate, speed: 0, distance: distance))
    let structure = WorkoutStructure(prescription: planned ? WorkoutPrescription(steps: steps) : nil, laps: laps)
    return reviewSessionEffort(blocks: buildBlocks(structure, zones: zones), samples: samples, zones: zones) { _ in zone }
}

private let recovery = Part(step: 9, intensity: .rest, meters: 10, pace: 6_000, from: 150, to: 120)

private func equal(_ parts: [Part], count: Int, target goal: StepTarget = target(250, 256)) -> SessionEffortReview? {
    let steps = (0..<count).flatMap { [step($0 * 2, parts.first?.meters ?? 0, goal), rest($0 * 2 + 1)] }
    let filled = parts.enumerated().flatMap { index, part -> [Part] in
        var main = part
        main.step = index * 2
        var pause = recovery
        pause.step = index * 2 + 1
        return [main, pause]
    }
    return review(steps, filled)
}

@Suite struct SessionEffortTests {
    @Test func continuousRunComparesItsHalvesAndSkipsTheFirstKilometerOnlyInTheHeartRate() throws {
        let result = try #require(review([step(0, 10_000, target(290, 304))], [
            Part(step: 0, meters: 1_000, pace: 280, from: 100), Part(step: 0, meters: 4_000, pace: 292, from: 144), Part(step: 0, meters: 5_000, pace: 295, from: 151),
        ]))
        let comparison = try #require(result.comparison)

        #expect(result.kind == .continuous)
        #expect(comparison.first.paceSeconds.rounded() == 290)
        #expect(comparison.first.heartRate == 144)
        #expect(comparison.last.paceSeconds.rounded() == 295)
        #expect(comparison.last.heartRate == 151)
        #expect(comparison.pace == .slightlySlower)
        #expect(comparison.heartRate == .higher)
        #expect(result.chart.pace.first?.count == 98)
        #expect(result.chart.pace.first?.first?.x == 0)
        #expect(result.chart.pace.first?.last?.x == result.chart.end)
        #expect(result.chart.marks.count == 10)
        #expect(result.chart.marks.map(\.kind).allSatisfy { $0 == .kilometer })
        #expect(result.chart.heartRateBands == [SessionEffortBand(from: 0, to: result.chart.end, low: 137, high: 144)])
    }

    @Test func thinnedSamplesDoNotLeakTheFirstStrideIntoTheLastPart() throws {
        let steps = [step(0, 10_400, target(290, 304)), step(1, 100, target(220, 226))]
        var samples: [FITSample] = []
        let easySeconds = 10.4 * 296
        for t in stride(from: 0.0, through: easySeconds + 22, by: 5) {
            let distance = t <= easySeconds ? t / 0.296 : 10_400 + (t - easySeconds) / 0.22
            samples.append(FITSample(t: t, heartRate: 150, speed: 3.4, distance: distance))
        }
        let laps = [
            LapSummary(stepIndex: 0, intensity: .active, startOffset: 0, timerSeconds: easySeconds, distance: 10_400, avgSpeed: 10_400 / easySeconds),
            LapSummary(stepIndex: 1, intensity: .active, startOffset: easySeconds, timerSeconds: 22, distance: 100, avgSpeed: 100 / 22),
        ]
        let structure = WorkoutStructure(prescription: WorkoutPrescription(steps: steps), laps: laps)
        let result = try #require(reviewSessionEffort(blocks: buildBlocks(structure, zones: zones), samples: samples, zones: zones) { _ in 2 })
        let last = try #require(result.chart.marks.last)

        #expect(result.chart.marks.count == 11)
        #expect(last.kind == .lastPart)
        #expect(abs(last.meters - 400) < 5)
        #expect(abs(last.paceSeconds - 296) < 1.5)
        #expect(result.chart.marks.dropLast().allSatisfy { abs($0.paceSeconds - 296) < 0.5 })
    }

    @Test func watchLapsOfOneKilometerGiveTheNumbers() throws {
        let result = try #require(review([step(0, 3_400, target(290, 304))], [
            Part(step: 0, meters: 1_000, pace: 293, from: 140), Part(step: 0, meters: 1_000, pace: 290, from: 146),
            Part(step: 0, meters: 1_000, pace: 299, from: 150), Part(step: 0, meters: 400, pace: 296, from: 152),
        ]))

        #expect(result.chart.marks.map { Int($0.paceSeconds.rounded()) } == [293, 290, 299, 296])
        #expect(result.chart.marks.map(\.heartRate) == [140, 146, 150, 152])
        #expect(result.chart.marks.last?.kind == .lastPart)
        #expect(result.chart.marks.last?.meters == 400)
    }

    @Test func paceTraceFollowsAChangeInsideTheKilometer() throws {
        let result = try #require(review([step(0, 4_000, target(290, 304))], [
            Part(step: 0, meters: 1_500, pace: 300, from: 145), Part(step: 0, meters: 500, pace: 270, from: 148), Part(step: 0, meters: 2_000, pace: 300, from: 150),
        ]))
        let trace = try #require(result.chart.pace.first)

        #expect((trace.map(\.value).min() ?? 0).rounded() == 270)
        #expect((trace.map(\.value).max() ?? 0).rounded() == 300)
        #expect(result.chart.marks.map { Int($0.paceSeconds.rounded()) } == [300, 285, 300, 300])
        #expect(result.chart.mark(at: 310)?.ordinal == 2)
        #expect(result.chart.mark(at: result.chart.end + 1) == nil)
    }

    @Test func pausesStayOutOfThePace() throws {
        let result = try #require(review([step(0, 6_000, target(290, 304))], [
            Part(step: 0, meters: 3_000, pace: 300, from: 140, stopped: 90), Part(step: 0, meters: 3_000, pace: 300, from: 140),
        ]))

        #expect(result.comparison?.paceDelta == 0)
        #expect(result.comparison?.last.heartRate == 140)
        #expect(result.chart.pace.first?.allSatisfy { abs($0.value - 300) < 3 } == true)
    }

    @Test func stridesAtTheEndStayOutOfTheContinuousRun() throws {
        var strides: [Part] = []
        for _ in 0..<6 {
            strides.append(Part(step: 1, meters: 100, pace: 220, from: 150, to: 175))
            strides.append(Part(step: 2, intensity: .rest, meters: 10, pace: 6_000, from: 160, to: 130))
        }
        let steps = [step(0, 6_000, target(290, 304)), step(1, 100, target(220, 226)), rest(2),
                     PrescribedStep(index: 3, intensity: .active, duration: .repeatSteps(fromIndex: 1, count: 6), target: .open)]
        let result = try #require(review(steps, [Part(step: 0, meters: 6_000, pace: 300, from: 140)] + strides))

        #expect(result.kind == .continuous)
        #expect(result.chart.meters.rounded() == 6_000)
        #expect(result.comparison?.pace == .same)
        #expect(result.targetTime.map { Int($0.inside.rounded()) } == 1_800)
        #expect(result.targetTime?.above == 0)
    }

    @Test func splitEasyRunWithTheSameTargetStaysContinuous() {
        let result = review([step(0, 6_000, target(290, 304)), step(1, 5_000, target(290, 304))], [
            Part(step: 0, meters: 6_000, pace: 300, from: 140), Part(step: 1, meters: 5_000, pace: 300, from: 140),
        ])

        #expect(result?.kind == .continuous)
        #expect(result?.comparison != nil)
    }

    @Test func looseStrideAfterTheEasyRunStaysOut() {
        let result = review([step(0, 6_000, target(290, 304)), step(1, 5_400, target(290, 304)), step(2, 100, target(220, 226))], [
            Part(step: 0, meters: 6_000, pace: 300, from: 140), Part(step: 1, meters: 5_400, pace: 300, from: 140), Part(step: 2, meters: 100, pace: 219, from: 160),
        ])

        #expect(result?.kind == .continuous)
        #expect(result?.chart.meters.rounded() == 11_400)
    }

    @Test func equalBlocksCompareTheFirstWithTheLast() throws {
        let result = try #require(equal([
            Part(step: 0, meters: 2_000, pace: 253, from: 161), Part(step: 0, meters: 2_000, pace: 251, from: 163),
            Part(step: 0, meters: 2_000, pace: 255, from: 164), Part(step: 0, meters: 2_000, pace: 253, from: 165),
        ], count: 4))

        #expect(result.kind == .equalBlocks)
        #expect(result.comparison?.first.ordinal == 1)
        #expect(result.comparison?.last.ordinal == 4)
        #expect(result.comparison?.pace == .same)
        #expect(result.comparison?.heartRateDelta == 4)
        #expect(result.comparison?.steadyBetween == true)
        #expect(result.chart.pace.count == 4)
        #expect(result.chart.paceBands.count == 4)
        #expect(result.targetTime.map { Int($0.above.rounded()) } == 2_024)
    }

    @Test func incompleteBlockStaysOutOfTheComparison() {
        let result = equal([
            Part(step: 0, meters: 2_000, pace: 253, from: 161), Part(step: 0, meters: 2_000, pace: 253, from: 165), Part(step: 0, meters: 1_200, pace: 290, from: 170),
        ], count: 4)

        #expect(result?.completed == 2)
        #expect(result?.total == 4)
        #expect(result?.comparison?.last.ordinal == 2)
        #expect(result?.comparison?.pace == .same)
    }

    @Test func lessThanTwoCompleteBlocksHaveNoComparison() {
        let result = equal([Part(step: 0, meters: 2_000, pace: 253, from: 161), Part(step: 0, meters: 1_200, pace: 290, from: 170)], count: 3)

        #expect(result?.kind == .equalBlocks)
        #expect(result?.comparison == nil)
        #expect(result?.completed == 1)
    }

    @Test func progressiveRunNeverReadsAsFasterAtTheEnd() throws {
        let result = try #require(review([step(0, 2_000, target(252, 258)), step(1, 2_000, target(247, 253)), step(2, 2_000, target(242, 248))], [
            Part(step: 0, meters: 2_000, pace: 255, from: 155), Part(step: 1, meters: 2_000, pace: 250, from: 160), Part(step: 2, meters: 2_000, pace: 239, from: 168),
        ]))

        #expect(result.kind == .differentBlocks)
        #expect(result.comparison == nil)
        #expect(result.groups.map { Int($0.paceSeconds.rounded()) } == [255, 250, 239])
        #expect(result.groups.map(\.heartRate) == [155, 160, 168])
        #expect(result.groups.map(\.status) == [.inTarget, .inTarget, .faster])
        #expect(result.onTarget == 2)
    }

    @Test func blocksWithTheSameDistanceAndTargetShareOneRow() throws {
        let steps = [step(0, 2_000, target(288, 302)), step(1, 1_000, target(250, 256)), step(2, 2_000, target(288, 302)), step(3, 1_000, target(250, 256))]
        let result = try #require(review(steps, [
            Part(step: 0, meters: 2_000, pace: 290, from: 140), Part(step: 1, meters: 1_000, pace: 262, from: 155),
            Part(step: 2, meters: 2_000, pace: 300, from: 144), Part(step: 3, meters: 1_000, pace: 253, from: 159),
        ]))

        #expect(result.groups.map(\.completed) == [2, 2])
        #expect(result.groups.map { Int($0.paceSeconds.rounded()) } == [295, 258])
        #expect(result.groups.map(\.status) == [.inTarget, .slower])
        #expect(result.groups.map(\.onTarget) == [2, 1])
        #expect(result.groups.map(\.sameStatus) == [true, false])
        #expect(result.onTarget == 3)
        #expect(result.targeted == 4)
    }

    @Test func moreThanFourGroupsKeepOnlyTheCount() throws {
        let paces = [300.0, 290, 280, 270, 260]
        let result = try #require(review(paces.enumerated().map { step($0.offset, 1_000, target($0.element - 3, $0.element + 3)) }, paces.enumerated().map {
            Part(step: $0.offset, meters: 1_000, pace: $0.element, from: 150)
        }))

        #expect(result.kind == .differentBlocks)
        #expect(result.groups.isEmpty)
        #expect(result.onTarget == 5)
        #expect(result.total == 5)
    }

    @Test func shortRepeatsUseTheHighestHeartRateAndHaveNoHeartRateTarget() throws {
        let result = try #require(equal([
            Part(step: 0, meters: 400, pace: 226, from: 140, to: 164), Part(step: 0, meters: 400, pace: 227, from: 145, to: 170), Part(step: 0, meters: 400, pace: 225, from: 148, to: 175),
        ], count: 3, target: target(222, 230)))

        #expect(result.kind == .shortRepeats)
        #expect(result.comparison?.first.heartRate == 164)
        #expect(result.comparison?.last.heartRate == 175)
        #expect(result.chart.heartRateBands.isEmpty)
        #expect(result.chart.paceBands.count == 3)
        #expect(result.targetTime == nil)
    }

    @Test func differentShortRepeatsKeepTheHighestHeartRate() throws {
        let result = try #require(review([step(0, 400, target(222, 230)), step(1, 200, target(216, 224))], [
            Part(step: 0, meters: 400, pace: 226, from: 140, to: 168), Part(step: 1, meters: 200, pace: 220, from: 150, to: 172),
        ]))

        #expect(result.kind == .differentBlocks)
        #expect(result.onlyShortRepeats)
        #expect(result.groups.map(\.heartRate) == [168, 172])
        #expect(result.targetTime == nil)
    }

    @Test func shortBlocksMixedWithLongOnesHaveNoHeartRateTarget() throws {
        let result = try #require(review([step(0, 1_500, target(226, 232)), step(1, 200, target(220, 226))], [
            Part(step: 0, meters: 1_500, pace: 229, from: 170), Part(step: 1, meters: 200, pace: 223, from: 172),
        ], zone: 4))

        #expect(result.kind == .differentBlocks)
        #expect(result.groups.map(\.heartRate) == [170, nil])
        #expect(result.chart.heartRateBands.count == 1)
        #expect(result.chart.heartRateBands.first?.high == 164)
    }

    @Test func runWithoutPlanHasHalvesWithoutTarget() throws {
        let result = try #require(review([], (0..<8).map { Part(step: $0, meters: 1_000, pace: $0 < 4 ? 330 : 320, from: 140) }, planned: false))

        #expect(result.kind == .continuous)
        #expect(!result.planned)
        #expect(result.comparison?.pace == .faster)
        #expect(result.comparison?.heartRate == .same)
        #expect(result.chart.heartRateBands.isEmpty && result.chart.paceBands.isEmpty)
        #expect(result.targetTime == nil)
    }

    @Test func runWithoutHeartRateKeepsThePace() {
        let result = review([step(0, 6_000, target(290, 304))], [Part(step: 0, meters: 6_000, pace: 300)])

        #expect(result?.comparison?.heartRate == nil)
        #expect(result?.comparison?.pace == .same)
        #expect(result?.chart.heartRate.isEmpty == true)
        #expect(result?.targetTime == nil)
    }

    @Test func unknownZoneHasNoHeartRateBandNorTime() {
        let result = review([step(0, 6_000, target(290, 304))], [Part(step: 0, meters: 6_000, pace: 300, from: 140)], zone: nil)

        #expect(result?.chart.heartRateBands.isEmpty == true)
        #expect(result?.chart.paceBands.count == 1)
        #expect(result?.targetTime == nil)
    }

    @Test(arguments: [
        (253.0, 253.0, SessionEffortPaceTrend.same), (253, 255, .same), (253, 256, .slightlySlower), (253, 259, .slower), (253, 250, .slightlyFaster), (253, 247, .faster),
    ])
    func paceTrendFollowsTheLimits(first: Double, last: Double, expected: SessionEffortPaceTrend) {
        let result = equal([Part(step: 0, meters: 1_000, pace: first, from: 160), Part(step: 0, meters: 1_000, pace: last, from: 160)], count: 2)
        #expect(result?.comparison?.pace == expected)
    }

    @Test(arguments: [(160, 162, SessionEffortHeartRateTrend.same), (160, 163, .higher), (160, 157, .lower)])
    func heartRateTrendFollowsTheLimits(first: Int, last: Int, expected: SessionEffortHeartRateTrend) {
        let result = equal([Part(step: 0, meters: 1_000, pace: 253, from: first), Part(step: 0, meters: 1_000, pace: 253, from: last)], count: 2)
        #expect(result?.comparison?.heartRate == expected)
    }

    @Test func skippedBlocksKeepOnlyTheChart() {
        let result = review([step(0, 3_000, .open, .warmup), step(1, 5_000, target(250, 256))], [Part(step: 0, intensity: .warmup, meters: 3_000, pace: 330, from: 130)])

        #expect(result?.comparison == nil)
        #expect(result?.chart.heartRate.isEmpty == false)
        #expect(result?.targetTime == nil)
    }

    @Test func vo2PaceTargetIsJudgedOnlyByPace() throws {
        let steps = [step(0, 1_500, target(226, 232)), rest(1), step(2, 1_500, target(226, 232))]
        let parts = [
            Part(step: 0, meters: 1_500, pace: 229, from: 150, to: 172), Part(step: 1, intensity: .rest, meters: 10, pace: 6_000, from: 150, to: 120),
            Part(step: 2, meters: 1_500, pace: 230, from: 150, to: 174),
        ]
        let vo2 = try #require(review(steps, parts, zone: 5))
        let threshold = try #require(review(steps, parts, zone: 4))

        #expect(vo2.kind == .equalBlocks)
        #expect(vo2.chart.heartRateBands.isEmpty)
        #expect(vo2.targetTime == nil)
        #expect(vo2.chart.paceBands.count == 2)
        #expect(vo2.comparison?.last.heartRate == 162)
        #expect(threshold.chart.heartRateBands.count == 2)
        #expect(threshold.targetTime != nil)
    }

    @Test func timeOnTargetSplitsBelowInsideAndAbove() throws {
        let result = try #require(review([step(0, 3_000, target(290, 304))], [
            Part(step: 0, meters: 1_000, pace: 300, from: 120), Part(step: 0, meters: 1_000, pace: 300, from: 140), Part(step: 0, meters: 1_000, pace: 300, from: 150),
        ]))
        let time = try #require(result.targetTime)

        #expect([time.below, time.inside, time.above].map { Int($0.rounded()) } == [300, 300, 300])
    }
}
