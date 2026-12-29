import Foundation
import GarminAPI
import LoopCore
import Metrics
import Testing
import WorkoutAnalysis
@testable import Insights

private func profile(_ legs: [(meters: Double, grade: Double)]) -> [(distance: Double, altitude: Double)] {
    var points: [(distance: Double, altitude: Double)] = [(0, 50)]
    for leg in legs {
        let start = points[points.count - 1]
        let count = Int(leg.meters / 10)
        for index in 1...count {
            let distance = Double(index) * leg.meters / Double(count)
            points.append((start.distance + distance, start.altitude + distance * leg.grade))
        }
    }
    return points
}

private let day = Day(iso: "2026-12-05")!
private let paces = TrainerPaces(easy: 340, long: 335, threshold: 260, vo2max: 240)
private let hillOnTheWayOut = profile([(1_000, 0), (200, 0.05), (1_800, 0)])
private let sprintLoop = profile([(1_000, 0), (100, 0.05), (3_900, 0)])

private func hillsWorkout(repeats: Int) -> TrainerWorkout {
    TrainerEngine.qualityWorkout(
        day: day,
        session: TrainerQualitySession(
            kind: .vo2max, method: .intervals, blocks: [TrainerQualityBlock(repeats: repeats, meters: 200)], closing: false, variant: .hills
        ),
        paces: paces, lowered: false, rationale: "r"
    )
}

private func hillRun(meters: Double) -> TrainerWorkout {
    TrainerEngine.hillRunWorkout(day: day, meters: meters, paces: paces, rationale: "r")
}

private func stepMeters(_ steps: [TrainerStep]) -> Double {
    steps.reduce(0.0) { $0 + $1.meters * Double($1.repeats) }
}

private func coursed(_ workout: TrainerWorkout, _ course: [(distance: Double, altitude: Double)], _ kind: CourseKind) throws -> TrainerWorkout {
    let need = try #require(TrainerEngine.hillNeed(of: workout))
    let hill = try #require(CourseSegments.hill(profile: course, kind: kind, hillMeters: need.hillMeters, approachMeters: need.approachMeters))
    return TrainerEngine.coursed(workout, profile: course, kind: kind, hill: hill)
}

@Suite struct TrainerEngineCourseHillTests {
    @Test func hillNeedComesFromTheSavedSteps() {
        #expect(TrainerEngine.hillNeed(of: hillsWorkout(repeats: 8)) == CourseHillNeed(hillMeters: 200, approachMeters: 3_000, repeats: 8))
        #expect(TrainerEngine.hillNeed(of: hillsWorkout(repeats: 6)) == CourseHillNeed(hillMeters: 200, approachMeters: 3_000, repeats: 6))
        #expect(TrainerEngine.hillNeed(of: hillRun(meters: 8_000)) == CourseHillNeed(hillMeters: 100, approachMeters: 6_800, repeats: 6))
        #expect(TrainerEngine.hillNeed(of: TrainerEngine.stridesWorkout(day: day, meters: 8_000, paces: paces, rationale: "r")) == nil)
        #expect(TrainerEngine.hillNeed(of: TrainerEngine.withTurn(hillsWorkout(repeats: 8))) == nil)
    }

    @Test(arguments: [6, 8]) func hillRepeatsKeepTheSavedShapeAndEndAtTheFoot(repeats: Int) throws {
        let workout = hillsWorkout(repeats: repeats)

        let result = try coursed(workout, hillOnTheWayOut, .outAndBack)
        let approach = result.steps.dropLast(2)
        let climb = result.steps[result.steps.count - 2]
        let descent = result.steps[result.steps.count - 1]

        #expect(approach.allSatisfy { $0.kind == .warmup && $0.course != nil })
        #expect(abs(stepMeters(Array(approach)) - 3_000) < 0.001)
        #expect(climb.kind == .work && climb.repeats == repeats && climb.meters == 200)
        #expect(descent.kind == .recovery && descent.repeats == repeats - 1 && descent.meters == 200)
        #expect(climb.course == TrainerStepCourse(kind: .climb, grade: climb.course?.grade ?? 0, lap: 2))
        #expect(abs((climb.course?.grade ?? 0) - 0.05) < 0.0001)
        #expect(descent.course?.kind == .descent)
        #expect(abs((descent.course?.grade ?? 0) + 0.05) < 0.0001)
        #expect(climb.paceLow == nil && climb.paceHigh == nil && climb.course?.paceShift == nil)
        #expect(descent.paceLow == nil && descent.paceHigh == nil && descent.course?.paceShift == nil)
        #expect(result.totalMeters == workout.totalMeters)
        #expect(abs(stepMeters(result.steps) - stepMeters(workout.steps)) < 0.001)
        #expect(result.title == workout.title)
        #expect(TrainerEngine.lastDescent(of: result)?.meters == 200)
    }

    @Test func onlyTheApproachGetsThePaceOfTheCourse() throws {
        let course = profile([(1_000, 0.03), (600, 0), (200, 0.05), (1_200, 0)])
        let workout = hillsWorkout(repeats: 8)

        let result = try coursed(workout, course, .outAndBack)
        let approach = Array(result.steps.dropLast(2))
        let warmup = try #require(workout.steps.first)

        #expect(approach.first?.course?.kind == .climb)
        #expect((approach.first?.paceLow ?? 0) > (warmup.paceLow ?? 0))
        #expect(approach.contains { $0.course?.role == .back })
        #expect(abs(stepMeters(approach) - 3_000) < 0.001)
    }

    @Test func climbAgainstTheDrawnDirectionStartsAtTheFarEnd() throws {
        let course = profile([(1_000, 0), (200, -0.05), (1_800, 0)])
        let workout = hillsWorkout(repeats: 8)
        let need = try #require(TrainerEngine.hillNeed(of: workout))
        let hill = try #require(CourseSegments.hill(profile: course, kind: .outAndBack, hillMeters: need.hillMeters, approachMeters: need.approachMeters))

        let result = TrainerEngine.coursed(workout, profile: course, kind: .outAndBack, hill: hill)

        #expect(hill.footMeters == 1_200 && hill.topMeters == 1_000)
        #expect(result.steps[result.steps.count - 2].course?.kind == .climb)
        #expect(abs((result.steps[result.steps.count - 2].course?.grade ?? 0) - 0.05) < 0.0001)
        #expect(abs(stepMeters(Array(result.steps.dropLast(2))) - 3_000) < 0.001)
    }

    @Test func hillRunOfEightKilometersEndsTheEasyPartAtTheFoot() throws {
        let workout = hillRun(meters: 8_000)

        let result = try coursed(workout, sprintLoop, .loop)
        let approach = Array(result.steps.dropLast(2))
        let climb = result.steps[result.steps.count - 2]
        let descent = result.steps[result.steps.count - 1]

        #expect(approach.allSatisfy { $0.kind == .steady })
        #expect(abs(stepMeters(approach) - 6_800) < 0.001)
        #expect(climb.repeats == 6 && climb.meters == 100 && climb.course?.kind == .climb && climb.paceLow == nil)
        #expect(descent.repeats == 5 && descent.meters == 100 && descent.course?.kind == .descent)
        #expect(result.totalMeters == 8_000)
        #expect(abs(stepMeters(result.steps) - stepMeters(workout.steps)) < 0.001)
    }

    @Test(arguments: [CourseKind.loop, .outAndBack, .pointToPoint]) func everyCourseKindKeepsTheDistance(kind: CourseKind) throws {
        let workout = hillsWorkout(repeats: 8)

        let result = try coursed(workout, hillOnTheWayOut, kind)

        #expect(result.totalMeters == workout.totalMeters)
        #expect(abs(stepMeters(result.steps) - stepMeters(workout.steps)) < 0.001)
        #expect(result.steps.suffix(2).map(\.repeats) == [8, 7])
    }

    @Test func approachOfTheSizeOfTheFootHasNoWayBack() throws {
        let course = profile([(3_000, 0), (200, 0.05), (800, 0)])

        let result = try coursed(hillsWorkout(repeats: 8), course, .pointToPoint)

        #expect(result.steps.dropLast(2).allSatisfy { $0.course?.role == .out })
        #expect(result.steps[result.steps.count - 2].course?.lap == 1)
    }

    @Test func stepLimitHoldsOnABumpyCourse() throws {
        let bumps = (0..<40).flatMap { _ in [(meters: 400.0, grade: 0.03), (meters: 400.0, grade: -0.03)] }
        let course = profile([(1_000, 0), (100, 0.05)] + bumps)
        let workout = hillRun(meters: 30_000)

        let result = try coursed(workout, course, .loop)

        #expect(result.steps.count <= 50)
        #expect(result.steps.dropLast(2).allSatisfy { $0.course != nil })
        #expect(result.steps.suffix(2).map(\.repeats) == [6, 5])
        #expect(abs(stepMeters(result.steps) - stepMeters(workout.steps)) < 0.001)
    }

    @Test func hillThatDoesNotFitFallsBackToTheCourseAsBefore() {
        let workout = hillsWorkout(repeats: 8)
        let far = CourseHill(footMeters: 3_400, topMeters: 3_600, grade: 0.05)
        let wrongSize = CourseHill(footMeters: 1_000, topMeters: 1_100, grade: 0.05)

        #expect(TrainerEngine.coursed(workout, profile: hillOnTheWayOut, kind: .loop, hill: far) == TrainerEngine.coursed(workout, profile: hillOnTheWayOut, kind: .loop))
        #expect(TrainerEngine.coursed(workout, profile: hillOnTheWayOut, kind: .loop, hill: wrongSize) == TrainerEngine.coursed(workout, profile: hillOnTheWayOut, kind: .loop))
    }

    @Test func inheritedCourseStillExpandsTheRepeats() {
        let old = TrainerEngine.coursed(hillsWorkout(repeats: 8), profile: hillOnTheWayOut, kind: .outAndBack)

        #expect(old.steps.allSatisfy { $0.repeats == 1 })
        #expect(old.steps.filter { $0.kind == .work }.count == 8)
        #expect(old.steps.filter { $0.kind == .recovery }.count == 7)
        #expect(TrainerEngine.hillNeed(of: old) == nil)
    }

    @Test func adjustmentFollowsTheSeriesSentToTheWatch() throws {
        let result = try coursed(hillsWorkout(repeats: 8), hillOnTheWayOut, .outAndBack)

        let targets = try #require(TrainerEngine.courseAdjustment(result)).targets
        let hill = targets.filter { $0.startMeters >= 3_000 - 0.001 }

        #expect(hill.count == 16)
        #expect(hill.map(\.startMeters) == stride(from: 3_000.0, to: 6_200, by: 200).map { $0 })
        #expect(hill.enumerated().allSatisfy { $1.terrain == ($0.isMultiple(of: 2) ? .climb : .descent) })
        #expect(hill.allSatisfy { $0.paceShift == 0 && $0.meters == 200 })
        #expect(abs(targets.filter { $0.startMeters < 3_000 - 0.001 }.reduce(0.0) { $0 + $1.meters } - 3_000) < 0.001)
    }

    @Test func watchStagesShowClimbAndDescentInEveryRepeat() throws {
        let workout = try coursed(hillsWorkout(repeats: 8), hillOnTheWayOut, .outAndBack)
        let approach = workout.steps.dropLast(2).map {
            PlannedStep(kind: .warmup, meters: $0.meters, target: .pace(fastest: $0.paceLow ?? 0, slowest: $0.paceHigh ?? 0))
        }
        let series = PlannedStep(kind: .other, repeats: 8, children: [
            PlannedStep(kind: .active, meters: 200), PlannedStep(kind: .recovery, meters: 200),
        ])
        let input = WatchRunInput(
            day: day, title: workout.title, workout: workout, steps: approach + [series],
            intervals: WatchRun.isIntervals(workout: workout, steps: approach + [series]), course: TrainerEngine.courseAdjustment(workout)
        )

        let plan = try #require(WatchRun.plan(input))
        let hill = plan.steps.suffix(16)

        #expect(plan.total == 6_200)
        #expect(hill.enumerated().allSatisfy { $1.terrain == ($0.isMultiple(of: 2) ? .climb : .descent) })
        #expect(hill.filter { $0.kind == .interval }.map(\.rep) == Array(1...8))
        #expect(hill.allSatisfy { $0.slow == 0 && $0.fast == 0 })
    }
}

@Suite struct TrainerEngineFastStretchesTests {
    private func stretch(_ start: Double, _ meters: Double) -> CourseStretchRange {
        CourseStretchRange(startMeters: start, meters: meters)
    }

    private func workout(_ kind: TrainerDayKind, _ steps: [TrainerStep], variant: TrainerVariant? = nil) -> TrainerWorkout {
        TrainerWorkout(day: day, kind: kind, title: "t", totalMeters: 0, steps: steps, rationale: "r", variant: variant)
    }

    @Test func thresholdWithStandingRestIsOneStretch() {
        let threshold = workout(.threshold, [
            TrainerStep(kind: .warmup, meters: 3_000, paceLow: 330, paceHigh: 350),
            TrainerStep(kind: .work, repeats: 5, meters: 2_000, paceLow: 255, paceHigh: 265, method: .cruiseIntervals),
            TrainerStep(kind: .recovery, repeats: 4, meters: 0, restSeconds: 90),
        ])

        #expect(TrainerEngine.fastStretches(of: threshold) == [stretch(3_000, 10_000)])
    }

    @Test func intervalsStartAtTheStridesAfterTheFixedWarmup() {
        let session = TrainerQualitySession(
            kind: .vo2max, method: .intervals, blocks: [TrainerQualityBlock(repeats: 5, meters: 1_000)], closing: true
        )
        let vo2 = TrainerEngine.qualityWorkout(day: day, session: session, paces: paces, lowered: false, rationale: "r")
        let stretches = TrainerEngine.fastStretches(of: vo2)

        #expect(vo2.steps.first?.kind == .warmup && vo2.steps.first?.meters == 3_000)
        #expect(stretches.first?.startMeters == 3_000)
        #expect(stretches.count == 1)
        #expect(stretches.first?.endMeters == vo2.steps.reduce(0.0) { $0 + $1.meters * Double($1.repeats) })
    }

    @Test func joggedRecoveryBetweenBlocksIsLeftOut() {
        let threshold = workout(.threshold, [
            TrainerStep(kind: .warmup, meters: 3_000, paceLow: 330, paceHigh: 350),
            TrainerStep(kind: .work, repeats: 3, meters: 2_000, paceLow: 255, paceHigh: 265, method: .cruiseIntervals),
            TrainerStep(kind: .recovery, repeats: 2, meters: 400),
        ])

        #expect(TrainerEngine.fastStretches(of: threshold) == [stretch(3_000, 2_000), stretch(5_400, 2_000), stretch(7_800, 2_000)])
    }

    @Test func easyRunWithStridesUsesTheStridesAtTheEnd() {
        let easy = TrainerEngine.stridesWorkout(day: day, meters: 8_000, paces: paces, rationale: "r")

        #expect(TrainerEngine.fastStretches(of: easy) == [stretch(7_400, 600)])
    }

    @Test func otherWorkoutsDoNotPreferFlatGround() {
        let steady = [TrainerStep(kind: .steady, meters: 10_000, paceLow: 330, paceHigh: 350)]

        #expect(TrainerEngine.fastStretches(of: workout(.long, steady)).isEmpty)
        #expect(TrainerEngine.fastStretches(of: workout(.easy, steady)).isEmpty)
        #expect(TrainerEngine.fastStretches(of: workout(.race, steady)).isEmpty)
        #expect(TrainerEngine.fastStretches(of: hillsWorkout(repeats: 8)).isEmpty)
        #expect(TrainerEngine.fastStretches(of: hillRun(meters: 8_000)).isEmpty)
    }

    @Test func flatFastPartPassesAndClimbUnderItFails() throws {
        let threshold = workout(.threshold, [
            TrainerStep(kind: .warmup, meters: 3_000, paceLow: 330, paceHigh: 350),
            TrainerStep(kind: .work, repeats: 2, meters: 2_000, paceLow: 255, paceHigh: 265, method: .cruiseIntervals),
            TrainerStep(kind: .recovery, meters: 0, restSeconds: 90),
        ])
        let stretches = TrainerEngine.fastStretches(of: threshold)
        let fast = stretches.reduce(0.0) { $0 + $1.meters }
        func uneven(_ course: [(distance: Double, altitude: Double)]) -> Double? {
            CourseSegments.unevenMeters(
                profile: course, route: CourseSegments.route(profile: course, kind: .loop, meters: 7_000), stretches: stretches
            )
        }

        let flat = try #require(uneven(profile([(1_000, 0.03), (6_000, 0)])))
        let hilly = try #require(uneven(profile([(3_000, 0), (1_000, 0.03), (3_000, 0)])))

        #expect(flat <= CourseSegmentsConstants.flatToleranceShare * fast)
        #expect(abs(hilly - 1_000) < 1)
        #expect(hilly > CourseSegmentsConstants.flatToleranceShare * fast)
    }
}
