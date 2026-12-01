import Foundation
import Metrics
import Testing
import TrainingCore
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
private let hillyLoop = profile([(1_000, 0), (1_000, 0.03), (1_000, 0), (1_000, -0.03), (1_000, 0)])

private func totalStepMeters(_ steps: [TrainerStep]) -> Double {
    steps.reduce(0.0) { $0 + $1.meters * Double($1.repeats) }
}

@Suite struct TrainerEngineCourseTests {
    @Test func continuousLongRunIsCutBySegmentAcrossTwoLaps() {
        let long = TrainerWorkout(
            day: day, kind: .long, title: "Longão 10 km", totalMeters: 10_000,
            steps: [TrainerStep(kind: .steady, meters: 10_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(long, profile: hillyLoop, kind: .loop)

        #expect(coursed.steps.count == 10)
        #expect(coursed.steps.map { $0.course?.lap } == [0, 0, 0, 0, 0, 1, 1, 1, 1, 1])
        #expect(coursed.steps.map { $0.course?.kind } == [.flat, .climb, .flat, .descent, .flat, .flat, .climb, .flat, .descent, .flat])
        #expect(coursed.steps[1].paceLow == 355 && coursed.steps[1].paceHigh == 375)
        #expect(coursed.steps[3].paceLow == 320 && coursed.steps[3].paceHigh == 340)
        #expect(coursed.steps[0].paceLow == 330)
        #expect(abs(totalStepMeters(coursed.steps) - 10_000) < 0.001)
        #expect(coursed.totalMeters == long.totalMeters)
        #expect(coursed.title == long.title)
        #expect(coursed.kind == long.kind)
    }

    @Test func thresholdRepeatsAreExpandedOntoTheCourse() {
        let threshold = TrainerWorkout(
            day: day, kind: .threshold, title: "Limiar 5×2 km", totalMeters: 13_000,
            steps: [
                TrainerStep(kind: .warmup, meters: 3_000, paceLow: 330, paceHigh: 350),
                TrainerStep(kind: .work, repeats: 5, meters: 2_000, paceLow: 255, paceHigh: 265, method: .cruiseIntervals),
                TrainerStep(kind: .recovery, repeats: 4, meters: 0, restSeconds: 90),
            ],
            rationale: "r", method: .cruiseIntervals
        )

        let coursed = TrainerEngine.coursed(threshold, profile: hillyLoop, kind: .loop)
        let work = coursed.steps.filter { $0.kind == .work }
        let recoveries = coursed.steps.filter { $0.kind == .recovery }

        #expect(coursed.steps.allSatisfy { $0.repeats == 1 })
        #expect(abs(totalStepMeters(work) - 10_000) < 0.001)
        #expect(recoveries.count == 4)
        #expect(recoveries.allSatisfy { $0.meters == 0 && $0.restSeconds == 90 && $0.course != nil })
        #expect(work.contains { $0.course?.kind == .climb && ($0.paceLow ?? 0) > 275 && ($0.paceLow ?? 0) < 280 })
        #expect(work.contains { $0.course?.kind == .descent && $0.paceLow == 245 })
        #expect(coursed.steps.first?.kind == .warmup)
        #expect(abs(totalStepMeters(coursed.steps) - 13_000) < 0.001)
        #expect(coursed.steps.filter { $0.kind == .work }.allSatisfy { $0.meters >= 400 })
    }

    @Test func stridesStayGroupedWithAverageTarget() {
        let easy = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem", totalMeters: 6_200,
            steps: [
                TrainerStep(kind: .steady, meters: 5_000, paceLow: 330, paceHigh: 350),
                TrainerStep(kind: .work, repeats: 6, meters: 100, paceLow: 220, paceHigh: 230, method: .strides),
                TrainerStep(kind: .recovery, repeats: 6, meters: 100, method: .strides),
            ],
            rationale: "r"
        )

        let coursed = TrainerEngine.coursed(easy, profile: hillyLoop, kind: .loop)
        let strides = coursed.steps.filter(\.isStrides)

        #expect(strides.count == 2)
        #expect(strides.map(\.repeats) == [6, 6])
        #expect(strides[0].paceLow == 220 && strides[0].paceHigh == 230)
        #expect(strides[0].course?.kind == .flat)
        #expect(strides[0].course?.lap == 1)
        #expect(abs(totalStepMeters(coursed.steps) - 6_200) < 0.001)
    }

    @Test func shortStepIsNotCutAndGetsWeightedTarget() {
        let workout = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem", totalMeters: 2_000,
            steps: [
                TrainerStep(kind: .steady, meters: 900, paceLow: 330, paceHigh: 350),
                TrainerStep(kind: .work, meters: 200, paceLow: 250, paceHigh: 260, method: .repetition),
                TrainerStep(kind: .steady, meters: 900, paceLow: 330, paceHigh: 350),
            ],
            rationale: "r"
        )

        let coursed = TrainerEngine.coursed(workout, profile: hillyLoop, kind: .loop)
        let repetition = coursed.steps.first { $0.method == .repetition }

        #expect(coursed.steps.filter { $0.method == .repetition }.count == 1)
        #expect((repetition?.paceLow ?? 0) > 260 && (repetition?.paceLow ?? 0) < 262.5)
        #expect(repetition?.meters == 200)
    }

    @Test func raceWorkoutIsUntouched() {
        let race = TrainerWorkout(
            day: day, kind: .race, title: "Prova", totalMeters: 10_000,
            steps: [TrainerStep(kind: .steady, meters: 10_000, paceLow: 250, paceHigh: 260)], rationale: "r"
        )

        #expect(TrainerEngine.coursed(race, profile: hillyLoop, kind: .loop) == race)
    }

    @Test func oldOutAndBackWorkoutIsUntouched() {
        let outAndBack = TrainerWorkout(
            day: day, kind: .long, title: "Longão 10 km", totalMeters: 10_000,
            steps: [
                TrainerStep(kind: .steady, meters: 5_000, paceLow: 330, paceHigh: 350, turnsAfter: true),
                TrainerStep(kind: .steady, meters: 5_000, paceLow: 330, paceHigh: 350),
            ],
            rationale: "r"
        )

        #expect(TrainerEngine.coursed(outAndBack, profile: hillyLoop, kind: .loop) == outAndBack)
    }

    @Test func raisesMinimumSegmentUntilGarminStepLimitFits() {
        let choppy = profile((0..<10).flatMap { _ in [(400.0, 0.03), (400.0, -0.03)] })
        let long = TrainerWorkout(
            day: day, kind: .long, title: "Longão 30 km", totalMeters: 30_000,
            steps: [TrainerStep(kind: .steady, meters: 30_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let plain = CourseSegments.segments(profile: choppy, kind: .loop, meters: 30_000)
        let coursed = TrainerEngine.coursed(long, profile: choppy, kind: .loop)

        #expect(plain.count > 50)
        #expect(coursed.steps.count <= 50)
        #expect(coursed.steps.count > 1)
        #expect(abs(totalStepMeters(coursed.steps) - 30_000) < 0.001)
    }

    @Test func outAndBackCourseMirrorsTargets() {
        let course = profile([(1_000, 0), (1_000, 0.03)])
        let long = TrainerWorkout(
            day: day, kind: .long, title: "Longão 4 km", totalMeters: 4_000,
            steps: [TrainerStep(kind: .steady, meters: 4_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(long, profile: course, kind: .outAndBack)

        #expect(coursed.steps.map { $0.course?.kind } == [.flat, .climb, .descent, .flat])
        #expect(coursed.steps.map(\.paceLow) == [330, 355, 320, 330])
        #expect(coursed.steps.map { $0.course?.paceShift } == [0, 25, -10, 0])
    }

    @Test func stepCourseDecodesFromOldJSONWithoutField() throws {
        let json = #"{"kind":"steady","repeats":1,"meters":1000,"paceLow":330,"paceHigh":350}"#

        let step = try JSONDecoder().decode(TrainerStep.self, from: Data(json.utf8))
        let course = TrainerStepCourse(kind: .climb, grade: 0.03, lap: 1)
        var coursed = step
        coursed.course = course
        let roundTrip = try JSONDecoder().decode(TrainerStep.self, from: JSONEncoder().encode(coursed))

        #expect(step.course == nil)
        #expect(roundTrip.course == course)
    }

    @Test func courseAdjustmentFollowsTheSentDistances() {
        let long = TrainerWorkout(
            day: day, kind: .long, title: "Longão 10 km", totalMeters: 10_000,
            steps: [TrainerStep(kind: .steady, meters: 10_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let adjustment = TrainerEngine.courseAdjustment(TrainerEngine.coursed(long, profile: hillyLoop, kind: .loop))

        #expect(adjustment?.targets.count == 10)
        #expect(adjustment?.targets.map(\.startMeters) == stride(from: 0.0, to: 10_000, by: 1_000).map { $0 })
        #expect(adjustment?.targets[1].terrain == .climb)
        #expect(adjustment?.targets[1].paceShift == 25)
        #expect(adjustment?.targets[6].lap == 1)
        #expect(TrainerEngine.courseAdjustment(long) == nil)
    }
}
