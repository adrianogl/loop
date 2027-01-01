import Foundation
import Metrics
import Testing
import LoopCore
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
private let steepCourse = profile([(1_000, 0), (1_000, 0.06), (1_000, 0), (1_000, -0.06)])
private let gentleCourse = profile([(1_000, 0), (1_000, 0.02), (1_000, 0), (1_000, -0.02)])
private let wallCourse = profile([(1_000, 0), (1_000, 0.20), (1_000, 0), (1_000, -0.20)])

private func freeShift(center: Double, grade: Double) -> Double {
    CourseSegments.paceShift(
        center: center, segment: CourseSegment(startMeters: 0, meters: 1_000, grade: grade, kind: .climb, lap: 0),
        maximumSlowdown: CourseSegmentsConstants.easyMaximumSlowdown
    )
}

private func workout(_ kind: TrainerDayKind, _ steps: [TrainerStep], method: TrainerMethod? = nil) -> TrainerWorkout {
    TrainerWorkout(
        day: day, kind: kind, title: "Treino", totalMeters: steps.reduce(0.0) { $0 + $1.meters * Double(max($1.repeats, 1)) }, steps: steps,
        rationale: "r", method: method
    )
}

private func shifts(_ workout: TrainerWorkout, on course: [(distance: Double, altitude: Double)]) -> [Double?] {
    TrainerEngine.coursed(workout, profile: course, kind: .pointToPoint).steps.map { $0.course?.paceShift }
}

private func close(_ value: Double?, _ expected: Double) -> Bool {
    value.map { abs($0 - expected) < 0.001 } ?? false
}

@Suite struct TrainerEngineCourseSlowdownTests {
    @Test func easyRunOnSteepClimbPassesTheDefaultCap() {
        let easy = workout(.easy, [TrainerStep(kind: .steady, meters: 4_000, paceLow: 290, paceHigh: 310)])

        let coursed = TrainerEngine.coursed(easy, profile: steepCourse, kind: .pointToPoint)
        let expected = freeShift(center: 300, grade: 0.06)

        #expect(expected > 50 && expected < 60)
        #expect(coursed.steps.map { $0.course?.kind } == [.flat, .climb, .flat, .descent])
        #expect(close(coursed.steps[1].course?.paceShift, expected))
        #expect(close(coursed.steps[1].paceLow, 290 + expected) && close(coursed.steps[1].paceHigh, 310 + expected))
        #expect(coursed.steps[0].course?.paceShift == 0)
    }

    @Test func easyRunOnGentleClimbKeepsTheSameTarget() {
        let easy = workout(.easy, [TrainerStep(kind: .steady, meters: 4_000, paceLow: 290, paceHigh: 310)])
        let capped = CourseSegments.paceShift(center: 300, segment: CourseSegment(startMeters: 0, meters: 1_000, grade: 0.02, kind: .climb, lap: 0))

        let result = shifts(easy, on: gentleCourse)

        #expect(capped < 25)
        #expect(close(result[1], capped))
    }

    @Test func easyClimbStopsAtNinetySeconds() {
        let long = workout(.long, [TrainerStep(kind: .steady, meters: 4_000, paceLow: 290, paceHigh: 310)])

        #expect(shifts(long, on: wallCourse)[1] == 90)
    }

    @Test func easyDescentKeepsItsCap() {
        let easy = workout(.easy, [TrainerStep(kind: .steady, meters: 4_000, paceLow: 290, paceHigh: 310)])

        #expect(shifts(easy, on: steepCourse)[3] == -10)
        #expect(shifts(easy, on: wallCourse)[3] == -10)
    }

    @Test func thresholdKeepsTheCapAndItsWarmupDoesNot() {
        let threshold = workout(.threshold, [
            TrainerStep(kind: .warmup, meters: 2_000, paceLow: 290, paceHigh: 310),
            TrainerStep(kind: .work, meters: 2_000, paceLow: 255, paceHigh: 265, method: .tempo),
        ], method: .tempo)
        let late = profile([(2_000, 0), (1_000, 0.06), (1_000, 0)])

        #expect(close(shifts(threshold, on: steepCourse)[1], freeShift(center: 300, grade: 0.06)))
        #expect(shifts(threshold, on: late) == [0, 25, 0])
    }

    @Test func vo2AndRacePaceKeepTheCap() {
        let late = profile([(1_000, 0), (1_000, 0.06)])
        let vo2 = workout(.vo2max, [TrainerStep(kind: .work, meters: 2_000, paceLow: 230, paceHigh: 240, method: .intervals)], method: .intervals)
        let unlabeled = workout(.vo2max, [TrainerStep(kind: .work, meters: 2_000, paceLow: 230, paceHigh: 240)])
        let pace = workout(.threshold, [TrainerStep(kind: .work, meters: 2_000, paceLow: 270, paceHigh: 280, method: .racePace)], method: .racePace)
        let goal = workout(.long, [TrainerStep(kind: .work, meters: 2_000, paceLow: 270, paceHigh: 280, method: .goalPace)])

        #expect(shifts(vo2, on: late) == [0, 25])
        #expect(shifts(unlabeled, on: late) == [0, 25])
        #expect(shifts(pace, on: late) == [0, 25])
        #expect(shifts(goal, on: late) == [0, 25])
    }

    @Test func fastBlockInsideLongKeepsTheCapAndTheEasyPartDoesNot() {
        let course = profile([(1_000, 0), (1_000, 0.06), (1_000, 0), (1_000, 0.06)])
        let long = workout(.long, [
            TrainerStep(kind: .steady, meters: 2_000, paceLow: 290, paceHigh: 310),
            TrainerStep(kind: .steady, meters: 2_000, paceLow: 270, paceHigh: 280, zone: TrainerZonesConstants.marathon),
        ])

        let result = shifts(long, on: course)

        #expect(result.count == 4)
        #expect(close(result[1], freeShift(center: 300, grade: 0.06)))
        #expect(result[3] == 25)
    }

    @Test func zoneComesFromTheStepAndNotFromThePace() {
        let slowFast = workout(.long, [TrainerStep(kind: .steady, meters: 4_000, paceLow: 400, paceHigh: 420, zone: TrainerZonesConstants.marathon)])
        let quickEasy = workout(.long, [TrainerStep(kind: .steady, meters: 4_000, paceLow: 230, paceHigh: 240, zone: 1)])

        #expect(shifts(slowFast, on: steepCourse)[1] == 25)
        #expect(close(shifts(quickEasy, on: steepCourse)[1], freeShift(center: 235, grade: 0.06)))
    }

    @Test func recoveryJogFollowsTheEasyLimit() {
        let course = profile([(1_000, 0.06), (1_000, 0)])
        let fartlek = workout(.optionalEasy, [
            TrainerStep(kind: .recovery, meters: 1_000, paceLow: 290, paceHigh: 310),
            TrainerStep(kind: .work, meters: 1_000, paceLow: 230, paceHigh: 240),
        ])

        #expect(close(shifts(fartlek, on: course)[0], freeShift(center: 300, grade: 0.06)))
    }

    @Test func workStepWithoutZoneKeepsTheCap() {
        let late = profile([(1_000, 0), (1_000, 0.06)])
        let bare = workout(.easy, [TrainerStep(kind: .work, meters: 2_000, paceLow: 290, paceHigh: 310)])

        #expect(shifts(bare, on: late) == [0, 25])
    }

    @Test func stepWithoutPaceHasNoShift() {
        let free = workout(.easy, [TrainerStep(kind: .steady, meters: 4_000)])

        let coursed = TrainerEngine.coursed(free, profile: steepCourse, kind: .pointToPoint)

        #expect(coursed.steps.allSatisfy { $0.paceLow == nil && $0.paceHigh == nil && $0.course?.paceShift == nil })
    }

    @Test func courseAdjustmentCarriesTheEasyShift() {
        let easy = workout(.easy, [TrainerStep(kind: .steady, meters: 4_000, paceLow: 290, paceHigh: 310)])

        let adjustment = TrainerEngine.courseAdjustment(TrainerEngine.coursed(easy, profile: steepCourse, kind: .pointToPoint))

        #expect(close(adjustment?.targets[1].paceShift, freeShift(center: 300, grade: 0.06)))
    }

    @Test func hillApproachFollowsTheEasyLimit() {
        let hills = TrainerWorkout(
            day: day, kind: .vo2max, title: "Subidas", totalMeters: 4_800,
            steps: [
                TrainerStep(kind: .warmup, meters: 3_000, paceLow: 290, paceHigh: 310),
                TrainerStep(kind: .work, repeats: 8, meters: 200, method: .intervals),
                TrainerStep(kind: .recovery, repeats: 7, meters: 200),
            ],
            rationale: "r", method: .intervals, variant: .hills
        )
        let course = profile([(1_000, 0), (1_000, 0.06), (1_000, 0), (200, 0.05), (800, 0)])
        let hill = CourseHill(footMeters: 3_000, topMeters: 3_200, grade: 0.05)

        let coursed = TrainerEngine.coursed(hills, profile: course, kind: .pointToPoint, hill: hill)
        let climb = coursed.steps.first { $0.kind == .warmup && $0.course?.kind == .climb }

        #expect(close(climb?.course?.paceShift, freeShift(center: 300, grade: 0.06)))
    }
}
