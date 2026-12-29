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
private let shortClimb = profile([(383, 0.05)])

private func hillsWorkout() -> TrainerWorkout {
    TrainerEngine.qualityWorkout(
        day: day,
        session: TrainerQualitySession(
            kind: .vo2max, method: .intervals, blocks: [TrainerQualityBlock(repeats: 8, meters: 200)], closing: false, variant: .hills
        ),
        paces: paces, lowered: false, rationale: "r"
    )
}

private func hillRun() -> TrainerWorkout {
    TrainerEngine.hillRunWorkout(day: day, meters: 9_000, paces: paces, rationale: "r")
}

private func coursed(_ workout: TrainerWorkout, _ course: [(distance: Double, altitude: Double)], _ kind: CourseKind) throws -> TrainerWorkout {
    let need = try #require(TrainerEngine.hillNeed(of: workout))
    let hill = try #require(CourseSegments.hill(profile: course, kind: kind, hillMeters: need.hillMeters, approachMeters: need.approachMeters))
    return TrainerEngine.coursed(workout, profile: course, kind: kind, hill: hill)
}

@Suite struct TrainerEngineCourseHillOutsideTests {
    @Test(arguments: [CourseKind.loop, .outAndBack, .pointToPoint]) func warmupStaysAsPrescribedAndTheRepeatsGetTheHill(kind: CourseKind) throws {
        let workout = hillsWorkout()

        let result = try coursed(workout, shortClimb, kind)
        let climb = result.steps[result.steps.count - 2]
        let descent = result.steps[result.steps.count - 1]

        #expect(result.steps.count == workout.steps.count)
        #expect(Array(result.steps.dropLast(2)) == Array(workout.steps.dropLast(2)))
        #expect(result.steps.dropLast(2).allSatisfy { $0.course == nil })
        #expect(result.steps.first?.kind == .warmup && result.steps.first?.meters == 3_000)
        #expect(climb.course == TrainerStepCourse(kind: .climb, grade: climb.course?.grade ?? 0, lap: 0))
        #expect(abs((climb.course?.grade ?? 0) - 0.05) < 0.0001)
        #expect(descent.course?.kind == .descent)
        #expect(abs((descent.course?.grade ?? 0) + 0.05) < 0.0001)
        #expect(climb.repeats == 8 && climb.meters == 200 && descent.repeats == 7 && descent.meters == 200)
        #expect(climb.paceLow == nil && climb.course?.paceShift == nil && descent.paceLow == nil && descent.course?.paceShift == nil)
        #expect(result.totalMeters == workout.totalMeters)
        #expect(result.title == workout.title)
        #expect(TrainerEngine.lastDescent(of: result)?.meters == 200)
    }

    @Test func easyPartOfTheHillRunStaysInOnePieceAtThePrescribedPace() throws {
        let workout = hillRun()

        let result = try coursed(workout, shortClimb, .outAndBack)
        let easy = try #require(result.steps.first)

        #expect(result.steps.count == 3)
        #expect(easy == workout.steps.first)
        #expect(easy.kind == .steady && easy.meters == 7_800 && easy.course == nil)
        #expect(result.steps.suffix(2).map(\.repeats) == [6, 5])
        #expect(result.steps.suffix(2).map { $0.course?.kind } == [.climb, .descent])
        #expect(result.totalMeters == 9_000)
    }

    @Test func courseWithAFlatStretchKeepsTheApproachOnIt() throws {
        let workout = hillsWorkout()

        let result = try coursed(workout, profile([(500, 0), (500, 0.05)]), .outAndBack)

        #expect(result.steps.dropLast(2).allSatisfy { $0.course != nil })
        #expect(result.steps.count > workout.steps.count)
    }

    @Test func resultIsTheSameEveryTime() throws {
        #expect(try coursed(hillsWorkout(), shortClimb, .outAndBack) == coursed(hillsWorkout(), shortClimb, .outAndBack))
        #expect(try coursed(hillsWorkout(), shortClimb, .outAndBack) == coursed(hillsWorkout(), shortClimb, .loop))
    }

    @Test func hillOfAnotherSizeFallsBackToTheCourseAsBefore() {
        let workout = hillsWorkout()
        let wrongSize = CourseHill(footMeters: 0, topMeters: 100, grade: 0.05, approachOutside: true)

        #expect(TrainerEngine.coursed(workout, profile: shortClimb, kind: .loop, hill: wrongSize) == TrainerEngine.coursed(workout, profile: shortClimb, kind: .loop))
    }

    @Test func adjustmentCoversOnlyTheRepeats() throws {
        let result = try coursed(hillsWorkout(), shortClimb, .outAndBack)

        let targets = try #require(TrainerEngine.courseAdjustment(result)).targets

        #expect(targets.count == 16)
        #expect(targets.map(\.startMeters) == stride(from: 3_000.0, to: 6_200, by: 200).map { $0 })
        #expect(targets.enumerated().allSatisfy { $1.terrain == ($0.isMultiple(of: 2) ? .climb : .descent) })
        #expect(targets.allSatisfy { $0.paceShift == 0 && $0.meters == 200 && $0.lap == 0 && $0.leg == nil })
    }

    @Test func watchStagesHaveNoTerrainOnTheWarmupAndClimbAndDescentOnTheRepeats() throws {
        let workout = try coursed(hillsWorkout(), shortClimb, .outAndBack)
        let prescribed = try #require(hillsWorkout().steps.first)
        let warmup = PlannedStep(kind: .warmup, meters: 3_000, target: .pace(fastest: prescribed.paceLow ?? 0, slowest: prescribed.paceHigh ?? 0))
        let series = PlannedStep(kind: .other, repeats: 8, children: [
            PlannedStep(kind: .active, meters: 200), PlannedStep(kind: .recovery, meters: 200),
        ])
        func input(_ course: CourseAdjustment?) -> WatchRunInput {
            WatchRunInput(
                day: day, title: workout.title, workout: workout, steps: [warmup, series],
                intervals: WatchRun.isIntervals(workout: workout, steps: [warmup, series]), course: course
            )
        }

        let plan = try #require(WatchRun.plan(input(TrainerEngine.courseAdjustment(workout))))
        let plain = try #require(WatchRun.plan(input(nil)))
        let first = try #require(plan.steps.first)
        let hill = plan.steps.suffix(16)

        #expect(plan.total == 6_200)
        #expect(plan.steps.count == 17)
        #expect(first.terrain == .none)
        #expect(first == plain.steps.first)
        #expect(first.slow > 0 && first.fast > 0)
        #expect(hill.enumerated().allSatisfy { $1.terrain == ($0.isMultiple(of: 2) ? .climb : .descent) })
        #expect(hill.filter { $0.kind == .interval }.map(\.rep) == Array(1...8))
    }
}
