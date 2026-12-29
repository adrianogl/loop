import Foundation
import FITReader
import Testing
import LoopCore
@testable import WorkoutAnalysis

private func step(_ index: Int, meters: Double, fastest: Double, slowest: Double) -> PrescribedStep {
    PrescribedStep(index: index, intensity: .active, duration: .distance(meters: meters), target: .speed(low: 1000 / slowest, high: 1000 / fastest))
}

private func block(_ index: Int, meters: Double, pace: Double, fastest: Double, slowest: Double, status: BlockStatus, climb: Double = 0, descent: Double = 0) -> WorkoutBlock {
    let seconds = pace * meters / 1000
    let lap = LapSummary(stepIndex: index, intensity: .active, startOffset: 0, timerSeconds: seconds, distance: meters, avgSpeed: meters / seconds, avgHeartRate: 145, climb: climb, descent: descent)
    return WorkoutBlock(
        kind: .active, ordinal: index + 1, label: "Bloco \(index + 1)", prescribed: step(index, meters: meters, fastest: fastest, slowest: slowest),
        laps: [lap], seconds: seconds, distance: meters, avgSpeed: meters / seconds, avgHeartRate: 145, maxHeartRate: 150, dominantZone: 2, status: status
    )
}

private let adjustment = CourseAdjustment(targets: [
    CourseTarget(startMeters: 0, meters: 1000, terrain: .flat, grade: 0, lap: 0, paceShift: 0),
    CourseTarget(startMeters: 1000, meters: 1000, terrain: .climb, grade: 0.03, lap: 0, paceShift: 16),
    CourseTarget(startMeters: 2000, meters: 1000, terrain: .descent, grade: -0.025, lap: 0, paceShift: -6),
    CourseTarget(startMeters: 3000, meters: 1000, terrain: .flat, grade: 0, lap: 1, paceShift: 0),
    CourseTarget(startMeters: 4000, meters: 1000, terrain: .climb, grade: 0.03, lap: 1, paceShift: 16),
    CourseTarget(startMeters: 5000, meters: 1000, terrain: .descent, grade: -0.025, lap: 1, paceShift: -6),
])

private func coursedBlocks(firstDescent: Double = 279, secondDescent: Double = 291) -> [WorkoutBlock] {
    [
        block(0, meters: 1000, pace: 298, fastest: 290, slowest: 304, status: .inTarget),
        block(1, meters: 1000, pace: 315, fastest: 306, slowest: 320, status: .inTarget, climb: 30),
        block(2, meters: 1000, pace: firstDescent, fastest: 284, slowest: 298, status: firstDescent < 284 ? .faster : .inTarget, descent: 25),
        block(3, meters: 1000, pace: 297, fastest: 290, slowest: 304, status: .inTarget),
        block(4, meters: 1000, pace: 316, fastest: 306, slowest: 320, status: .inTarget, climb: 30),
        block(5, meters: 1000, pace: secondDescent, fastest: 284, slowest: 298, status: secondDescent < 284 ? .faster : .inTarget, descent: 25),
    ]
}

private func turnedAdjustment(out: CourseTargetLeg?, back: CourseTargetLeg?) -> CourseAdjustment {
    CourseAdjustment(targets: [
        CourseTarget(startMeters: 0, meters: 1000, terrain: .flat, grade: 0, lap: 0, paceShift: 0, leg: out),
        CourseTarget(startMeters: 1000, meters: 1000, terrain: .climb, grade: 0.03, lap: 0, paceShift: 16, leg: out),
        CourseTarget(startMeters: 2000, meters: 1000, terrain: .descent, grade: -0.03, lap: 0, paceShift: -6, leg: out),
        CourseTarget(startMeters: 3000, meters: 1000, terrain: .flat, grade: 0, lap: 0, paceShift: 0, leg: out),
        CourseTarget(startMeters: 4000, meters: 1000, terrain: .flat, grade: 0, lap: 1, paceShift: 0, leg: back),
        CourseTarget(startMeters: 5000, meters: 1000, terrain: .climb, grade: 0.03, lap: 1, paceShift: 16, leg: back),
        CourseTarget(startMeters: 6000, meters: 1000, terrain: .descent, grade: -0.03, lap: 1, paceShift: -6, leg: back),
        CourseTarget(startMeters: 7000, meters: 1000, terrain: .flat, grade: 0, lap: 1, paceShift: 0, leg: back),
    ])
}

private func turnedBlocks(firstDescent: Double = 279, secondDescent: Double = 291) -> [WorkoutBlock] {
    [
        block(0, meters: 1000, pace: 298, fastest: 290, slowest: 304, status: .inTarget),
        block(1, meters: 1000, pace: 315, fastest: 306, slowest: 320, status: .inTarget, climb: 30),
        block(2, meters: 1000, pace: firstDescent, fastest: 284, slowest: 298, status: firstDescent < 284 ? .faster : .inTarget, descent: 30),
        block(3, meters: 1000, pace: 297, fastest: 290, slowest: 304, status: .inTarget),
        block(4, meters: 1000, pace: 297, fastest: 290, slowest: 304, status: .inTarget),
        block(5, meters: 1000, pace: 316, fastest: 306, slowest: 320, status: .inTarget, climb: 30),
        block(6, meters: 1000, pace: secondDescent, fastest: 284, slowest: 298, status: secondDescent < 284 ? .faster : .inTarget, descent: 30),
        block(7, meters: 1000, pace: 297, fastest: 290, slowest: 304, status: .inTarget),
    ]
}

private func descentFinding(_ blocks: [WorkoutBlock], _ adjustment: CourseAdjustment, at position: Int = 2) -> Finding? {
    assess(blocks, context: AssessmentContext(course: adjustment)).attention.first { $0.kind == .courseDescentFaster && $0.blockOrdinal == position }
}

private func moved(_ adjustment: CourseAdjustment, _ index: Int, start: Double? = nil, grade: Double? = nil) -> CourseAdjustment {
    var result = adjustment
    if let start { result.targets[index].startMeters = start }
    if let grade { result.targets[index].grade = grade }
    return result
}

private func near(_ value: Double?, _ expected: Double) -> Bool {
    value.map { abs($0 - expected) < 0.01 } ?? false
}

private func kilometers(_ blocks: [WorkoutBlock]) -> BlockKilometers {
    Dictionary(uniqueKeysWithValues: blocks.enumerated().map { ($0.offset, [$0.element]) })
}

@Suite struct CourseReviewTests {
    @Test func blocksMatchTargetsByPrescribedDistance() {
        let warmup = WorkoutBlock(
            kind: .warmup, ordinal: 1, label: "Aquecimento", prescribed: nil, laps: [], seconds: 60, distance: 200,
            avgSpeed: 3, avgHeartRate: nil, maxHeartRate: nil, dominantZone: nil, status: .noTarget
        )
        let blocks = [warmup] + coursedBlocks()

        let targets = courseTargets(blocks, adjustment: adjustment)

        #expect(targets[0] == nil)
        #expect(targets[2]?.terrain == .climb)
        #expect(targets[6]?.lap == 1)
    }

    @Test func reviewCountsInTargetAndPicksTheSteepestClimb() {
        let review = reviewCourse(coursedBlocks(), adjustment: adjustment)

        #expect(review.total == 6)
        #expect(review.inTarget == 5)
        #expect(review.highlight?.position == 1)
        #expect(near(review.highlight?.pace, 315))
        #expect(near(review.highlight?.flatSlowest, 304))
        #expect(review.rows[2].status == .faster)
    }

    @Test func coursedRunSkipsElevationDiscountAndFlagsFastDescent() {
        let blocks = coursedBlocks()

        let plain = assess(blocks, context: AssessmentContext(kilometers: kilometers(blocks)))
        let coursed = assess(blocks, context: AssessmentContext(kilometers: kilometers(blocks), course: adjustment))

        #expect(plain.positives.contains { $0.kind == .climbSlower || $0.kind == .descentFaster })
        #expect(plain.negatives.contains { $0.kind == .blockOffTarget })
        #expect(!coursed.positives.contains { $0.kind == .climbSlower || $0.kind == .descentFaster })
        #expect(!coursed.negatives.contains { $0.kind == .blockOffTarget })
        let attention = coursed.attention.first { $0.kind == .courseDescentFaster }
        #expect(attention?.blockOrdinal == 2)
        #expect(attention?.facts[FindingFact.ordinal] == 1)
        #expect(attention?.facts[FindingFact.lap] == 1)
        #expect(near(attention?.facts[FindingFact.nextLapPace], 291))
    }

    @Test func slowDescentStaysNegative() {
        var blocks = coursedBlocks()
        blocks[2].status = .slower

        let coursed = assess(blocks, context: AssessmentContext(course: adjustment))

        #expect(coursed.negatives.contains { $0.kind == .blockOffTarget && $0.blockOrdinal == 2 })
        #expect(!coursed.attention.contains { $0.kind == .courseDescentFaster })
    }

    @Test func fastDescentDoesNotLowerTheScore() {
        let blocks = coursedBlocks(firstDescent: 255)
        let clean = coursedBlocks(firstDescent: 291)

        let plain = scoreWorkout(blocks: blocks, zones: nil, previous: [])
        let coursed = scoreWorkout(blocks: blocks, zones: nil, previous: [], course: adjustment)
        let reference = scoreWorkout(blocks: clean, zones: nil, previous: [], course: adjustment)

        #expect((plain?.value ?? 0) < (coursed?.value ?? 0))
        #expect(coursed?.value == reference?.value)
    }

    @Test func fastClimbStillCountsAgainstTheScore() {
        var blocks = coursedBlocks(firstDescent: 291)
        blocks[1] = block(1, meters: 1000, pace: 290, fastest: 306, slowest: 320, status: .faster, climb: 30)

        let coursed = scoreWorkout(blocks: blocks, zones: nil, previous: [], course: adjustment)
        let clean = scoreWorkout(blocks: coursedBlocks(firstDescent: 291), zones: nil, previous: [], course: adjustment)

        #expect((coursed?.value ?? 0) < (clean?.value ?? 0))
    }

    @Test func descentOnTheWayOutIsNotComparedWithTheWayBack() {
        let finding = descentFinding(turnedBlocks(), turnedAdjustment(out: .out, back: .back))

        #expect(finding != nil)
        #expect(finding?.facts[FindingFact.nextLapPace] == nil)
        #expect(finding?.facts[FindingFact.lap] == nil)
        #expect(finding?.facts[FindingFact.courseLeg] == CourseTargetLeg.out.fact)
        #expect(finding?.facts[FindingFact.ordinal] == 1)
    }

    @Test func descentOnTheWayBackIsNotCalledALap() {
        let finding = descentFinding(turnedBlocks(firstDescent: 291, secondDescent: 279), turnedAdjustment(out: .out, back: .back), at: 6)

        #expect(finding != nil)
        #expect(finding?.facts[FindingFact.lap] == nil)
        #expect(finding?.facts[FindingFact.nextLapPace] == nil)
        #expect(finding?.facts[FindingFact.courseLeg] == CourseTargetLeg.back.fact)
    }

    @Test func leftoverAfterALapComparesTheSameDescentOnTheWayOut() {
        let finding = descentFinding(turnedBlocks(), turnedAdjustment(out: nil, back: .out))

        #expect(finding?.facts[FindingFact.lap] == 1)
        #expect(near(finding?.facts[FindingFact.nextLapPace], 291))
        #expect(finding?.facts[FindingFact.nextCourseLeg] == CourseTargetLeg.out.fact)
    }

    @Test func twoFullLapsDoNotMarkTheNextOneAsTheWayOut() {
        let finding = descentFinding(coursedBlocks(), adjustment)

        #expect(near(finding?.facts[FindingFact.nextLapPace], 291))
        #expect(finding != nil && finding?.facts[FindingFact.nextCourseLeg] == nil)
    }

    @Test func oldRecordOnlyComparesDescentsAtTheSamePlace() {
        let old = turnedAdjustment(out: nil, back: nil)

        #expect(near(descentFinding(turnedBlocks(), old)?.facts[FindingFact.nextLapPace], 291))
        #expect(near(descentFinding(turnedBlocks(), moved(old, 6, start: 6050))?.facts[FindingFact.nextLapPace], 291))
        #expect(descentFinding(turnedBlocks(), moved(old, 6, start: 6060)) != nil)
        #expect(descentFinding(turnedBlocks(), moved(old, 6, start: 6060))?.facts[FindingFact.nextLapPace] == nil)
        #expect(descentFinding(turnedBlocks(), moved(old, 6, grade: -0.036))?.facts[FindingFact.nextLapPace] == nil)
        #expect(near(descentFinding(turnedBlocks(), moved(old, 6, grade: -0.034))?.facts[FindingFact.nextLapPace], 291))
        #expect(descentFinding(turnedBlocks(), old)?.facts[FindingFact.lap] == 1)
        #expect(descentFinding(turnedBlocks(), old)?.facts[FindingFact.courseLeg] == nil)
    }

    @Test func targetLegIsOptionalInJSON() throws {
        let old = #"{"startMeters":0,"meters":1000,"terrain":"descent","grade":-0.03,"lap":1,"paceShift":-6}"#
        let lap = CourseTarget(startMeters: 0, meters: 1000, terrain: .descent, grade: -0.03, lap: 1, paceShift: -6)
        let back = CourseTarget(startMeters: 0, meters: 1000, terrain: .descent, grade: -0.03, lap: 1, paceShift: -6, leg: .back)

        let decoded = try JSONDecoder().decode(CourseTarget.self, from: Data(old.utf8))
        let lapJSON = String(decoding: try JSONEncoder().encode(lap), as: UTF8.self)
        let backJSON = String(decoding: try JSONEncoder().encode(back), as: UTF8.self)

        #expect(decoded == lap)
        #expect(decoded.leg == nil)
        #expect(!lapJSON.contains("leg"))
        #expect(backJSON.contains(#""leg":"back""#))
        #expect(try JSONDecoder().decode(CourseTarget.self, from: Data(backJSON.utf8)) == back)
    }
}
