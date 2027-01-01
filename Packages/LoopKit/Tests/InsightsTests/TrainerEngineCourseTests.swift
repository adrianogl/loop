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
private let slopedLoop = profile([(1_000, 0.03), (1_000, -0.03)])
private let crestedCourse = profile([(1_000, 0), (550, 0.06), (350, 0), (350, -0.08), (5_750, 0)])
private let hillyLoop = profile([(1_000, 0), (1_000, 0.03), (1_000, 0), (1_000, -0.03), (1_000, 0)])

private func easyClimb(_ grade: Double, center: Double = 340) -> Double {
    CourseSegments.paceShift(
        center: center, segment: CourseSegment(startMeters: 0, meters: 1_000, grade: grade, kind: .climb, lap: 0),
        maximumSlowdown: CourseSegmentsConstants.easyMaximumSlowdown
    )
}

private func near(_ values: [Double?], _ expected: [Double]) -> Bool {
    values.count == expected.count && zip(values, expected).allSatisfy { value, target in value.map { abs($0 - target) < 0.001 } ?? false }
}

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
        #expect(near([coursed.steps[1].paceLow, coursed.steps[1].paceHigh], [330 + easyClimb(0.03), 350 + easyClimb(0.03)]))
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

        let coursed = TrainerEngine.coursed(workout, profile: profile([(1_000, 0), (1_000, 0.03)]), kind: .loop)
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
        #expect(near(coursed.steps.map(\.paceLow), [330, 330 + easyClimb(0.03), 320, 330]))
        #expect(near(coursed.steps.map { $0.course?.paceShift }, [0, easyClimb(0.03), -10, 0]))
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
        #expect(near([adjustment?.targets[1].paceShift], [easyClimb(0.03)]))
        #expect(adjustment?.targets[6].lap == 1)
        #expect(TrainerEngine.courseAdjustment(long) == nil)
    }

    @Test func turnInsideARepKeepsTheTotal() {
        let course = profile([(1_500, 0), (1_000, 0.03), (1_000, 0)])
        let workout = TrainerWorkout(
            day: day, kind: .vo2max, title: "VO2 5×1 km", totalMeters: 8_000,
            steps: [
                TrainerStep(kind: .warmup, meters: 3_000, paceLow: 330, paceHigh: 350),
                TrainerStep(kind: .work, repeats: 5, meters: 1_000, paceLow: 235, paceHigh: 245, method: .intervals),
                TrainerStep(kind: .recovery, repeats: 4, meters: 0, restSeconds: 120),
            ],
            rationale: "r", method: .intervals
        )

        let route = CourseRoute.plan(kind: .outAndBack, courseMeters: 3_500, workoutMeters: 8_000)
        let coursed = TrainerEngine.coursed(workout, profile: course, kind: .outAndBack)
        let recoveries = coursed.steps.filter { $0.kind == .recovery }
        let kinds = coursed.steps.map(\.kind)
        let expectedKinds: [TrainerStepKind] = [
            .warmup, .warmup, .warmup, .work, .work, .recovery, .work, .work, .recovery, .work, .work, .recovery, .work, .recovery, .work, .work,
        ]

        #expect(route.turns == [3_500, 7_500])
        #expect(coursed.steps != workout.steps)
        #expect(abs(totalStepMeters(coursed.steps) - workout.totalMeters) < 0.001)
        #expect(abs(totalStepMeters(coursed.steps.filter { $0.kind == TrainerStepKind.warmup }) - 3_000) < 0.001)
        #expect(abs(totalStepMeters(coursed.steps.filter { $0.kind == TrainerStepKind.work }) - 5_000) < 0.001)
        #expect(recoveries.count == 4)
        #expect(recoveries.allSatisfy { $0.meters == 0 && $0.restSeconds == 120 })
        #expect(kinds == expectedKinds)
        #expect(coursed.steps.allSatisfy { $0.turnsAfter == nil })
        #expect(coursed.steps.contains { $0.course?.lap == 1 } && coursed.steps.contains { $0.course?.lap == 3 })
        #expect(coursed.totalMeters == workout.totalMeters)
        #expect(coursed.title == workout.title)
        #expect(coursed.kind == workout.kind)
        #expect(coursed.steps.count <= 50)
    }

    @Test func shortWorkoutOnALoopComesBackWithMirroredTargets() {
        let long = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem 4 km", totalMeters: 4_000,
            steps: [TrainerStep(kind: .steady, meters: 4_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(long, profile: hillyLoop, kind: .loop)

        #expect(coursed.steps.map { $0.course?.kind } == [.flat, .climb, .descent, .flat])
        #expect(coursed.steps.map { $0.course?.lap } == [0, 0, 1, 1])
        #expect(near(coursed.steps.map(\.paceLow), [330, 330 + easyClimb(0.03), 320, 330]))
        #expect(coursed.steps.map(\.meters) == [1_000, 1_000, 1_000, 1_000])
        #expect(coursed.steps.allSatisfy { $0.turnsAfter == nil })
        #expect(coursed.totalMeters == long.totalMeters)
    }

    @Test func stepLimitHoldsWithTheExtraOutAndBack() {
        let choppy = profile((0..<10).flatMap { _ in [(400.0, 0.03), (400.0, -0.03)] })
        let long = TrainerWorkout(
            day: day, kind: .long, title: "Longão 28 km", totalMeters: 28_000,
            steps: [TrainerStep(kind: .steady, meters: 28_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let route = CourseRoute.plan(kind: .loop, courseMeters: 8_000, workoutMeters: 28_000)
        let coursed = TrainerEngine.coursed(long, profile: choppy, kind: .loop)

        #expect(route.legs.map(\.role) == [.lap, .lap, .lap, .out, .back])
        #expect(coursed.steps.count <= 50)
        #expect(coursed.steps.count > 1)
        #expect(coursed.steps.contains { $0.course?.lap == 4 })
        #expect(abs(totalStepMeters(coursed.steps) - 28_000) < 0.001)
    }

    @Test func stepLimitHoldsWithThreeHundredMeterSegments() {
        let choppy = profile((0..<10).flatMap { _ in [(300.0, 0.03), (300.0, -0.03)] })
        let long = TrainerWorkout(
            day: day, kind: .long, title: "Longão 28 km", totalMeters: 28_000,
            steps: [TrainerStep(kind: .steady, meters: 28_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(long, profile: choppy, kind: .loop)

        #expect(CourseSegments.segments(profile: choppy, kind: .loop, meters: 28_000).count > 50)
        #expect(coursed.steps.count <= 50)
        #expect(coursed.steps.count > 1)
        #expect(abs(totalStepMeters(coursed.steps) - 28_000) < 0.001)
    }

    @Test func climbAndDescentOnTheWayOutBecomeSeparateStepsBothWays() {
        let run = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem 12 km", totalMeters: 12_000,
            steps: [TrainerStep(kind: .steady, meters: 12_000, paceLow: 290, paceHigh: 304)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(run, profile: crestedCourse, kind: .pointToPoint)
        let grades = coursed.steps.map { $0.course?.grade ?? 1 }

        #expect(coursed.steps.map { $0.course?.kind } == [.flat, .climb, .flat, .descent, .flat, .flat, .climb, .flat, .descent, .flat])
        #expect(coursed.steps.map(\.meters) == [1_000, 550, 350, 350, 3_750, 3_750, 350, 350, 550, 1_000])
        #expect(coursed.steps.map { $0.course?.role } == [.out, .out, .out, .out, .out, .back, .back, .back, .back, .back])
        #expect(zip(grades, [0, 0.06, 0, -0.08, 0, 0, 0.08, 0, -0.06, 0]).allSatisfy { abs($0 - $1) < 0.0001 })
        let gentler = easyClimb(0.06, center: 297)
        let steeper = easyClimb(0.08, center: 297)
        #expect(gentler > 25 && steeper > gentler)
        #expect(near(coursed.steps.map(\.paceLow), [290, 290 + gentler, 290, 280, 290, 290, 290 + steeper, 290, 280, 290]))
        #expect(near(coursed.steps.map(\.paceHigh), [304, 304 + gentler, 304, 294, 304, 304, 304 + steeper, 304, 294, 304]))
        #expect(abs(totalStepMeters(coursed.steps) - 12_000) < 0.001)
    }

    @Test func thresholdWithWarmupKeepsTheCrestApartAndFitsTheWatch() {
        let threshold = TrainerWorkout(
            day: day, kind: .threshold, title: "Limiar 5×2 km", totalMeters: 13_000,
            steps: [
                TrainerStep(kind: .warmup, meters: 3_000, paceLow: 330, paceHigh: 350),
                TrainerStep(kind: .work, repeats: 5, meters: 2_000, paceLow: 255, paceHigh: 265, method: .cruiseIntervals),
                TrainerStep(kind: .recovery, repeats: 4, meters: 0, restSeconds: 90),
            ],
            rationale: "r", method: .cruiseIntervals
        )

        let coursed = TrainerEngine.coursed(threshold, profile: crestedCourse, kind: .pointToPoint)
        let warmup = coursed.steps.filter { $0.kind == .warmup }
        let work = coursed.steps.filter { $0.kind == .work }

        #expect(warmup.map(\.meters) == [1_000, 550, 350, 350, 750])
        #expect(warmup.map { $0.course?.kind } == [.flat, .climb, .flat, .descent, .flat])
        #expect(work.map(\.meters) == [2_000, 1_500, 500, 2_000, 2_000, 450, 550, 1_000])
        #expect(work[6].course?.kind == .descent)
        #expect(abs((work[6].course?.grade ?? 0) + 0.06) < 0.0001)
        #expect(coursed.steps.allSatisfy { $0.kind == .recovery || $0.meters >= 300 })
        #expect(coursed.steps.count <= 50)
        #expect(abs(totalStepMeters(coursed.steps) - 13_000) < 0.001)
    }

    @Test func shortLeftoverUnderASlopeKeepsTheTotalAndTheWeightedTarget() {
        let long = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem 2,5 km", totalMeters: 2_500,
            steps: [TrainerStep(kind: .steady, meters: 2_500, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(long, profile: slopedLoop, kind: .loop)
        let last = coursed.steps.last
        let shift = (1_000 * -10.0 + 250 * easyClimb(0.03) + 250 * -10) / 1_500

        #expect(coursed.steps.map(\.meters) == [1_000, 1_500])
        #expect(coursed.steps.allSatisfy { $0.meters >= 300 })
        #expect(coursed.steps.count <= 50)
        #expect(abs(totalStepMeters(coursed.steps) - 2_500) < 0.001)
        #expect(near([coursed.steps[0].course?.paceShift], [easyClimb(0.03)]))
        #expect(abs((last?.course?.paceShift ?? 0) - shift) < 0.001)
        #expect(abs((last?.paceLow ?? 0) - (330 + shift)) < 0.001)
        #expect(last?.course?.kind == .descent)
        #expect(abs((last?.course?.grade ?? 0) + 0.02) < 0.0001)
    }

    @Test func threeHundredMeterLeftoverKeepsItsOwnSteps() {
        let long = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem 2,6 km", totalMeters: 2_600,
            steps: [TrainerStep(kind: .steady, meters: 2_600, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(long, profile: slopedLoop, kind: .loop)

        #expect(coursed.steps.map(\.meters) == [1_000, 1_000, 300, 300])
        #expect(coursed.steps.map { $0.course?.kind } == [.climb, .descent, .climb, .descent])
        #expect(near(coursed.steps.map(\.paceLow), [330 + easyClimb(0.03), 320, 330 + easyClimb(0.03), 320]))
        #expect(abs(totalStepMeters(coursed.steps) - 2_600) < 0.001)
    }

    @Test func stepShorterThanFourHundredMetersIsNotCut() {
        let workout = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem 2,35 km", totalMeters: 2_350,
            steps: [
                TrainerStep(kind: .steady, meters: 2_000, paceLow: 330, paceHigh: 350),
                TrainerStep(kind: .steady, meters: 350, paceLow: 330, paceHigh: 350),
            ],
            rationale: "r"
        )

        let coursed = TrainerEngine.coursed(workout, profile: slopedLoop, kind: .loop)

        #expect(coursed.steps.map(\.meters) == [1_000, 1_000, 350])
        #expect(abs(totalStepMeters(coursed.steps) - 2_350) < 0.001)
    }

    @Test func pieceOverTheTurnIsNamedByItsAverageGrade() {
        let workout = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem 2,5 km", totalMeters: 2_500,
            steps: [
                TrainerStep(kind: .steady, meters: 2_000, paceLow: 330, paceHigh: 350),
                TrainerStep(kind: .steady, meters: 500, paceLow: 330, paceHigh: 350),
            ],
            rationale: "r"
        )

        let coursed = TrainerEngine.coursed(workout, profile: slopedLoop, kind: .loop)
        let last = coursed.steps.last

        #expect(coursed.steps.map(\.meters) == [1_000, 1_000, 500])
        let shift = (easyClimb(0.03) - 10) / 2
        #expect(abs((last?.course?.paceShift ?? 0) - shift) < 0.001)
        #expect(abs((last?.paceLow ?? 0) - (330 + shift)) < 0.001)
        #expect(abs((last?.paceHigh ?? 0) - (350 + shift)) < 0.001)
        #expect(last?.course?.kind == .flat)
        #expect(abs(last?.course?.grade ?? 1) < 0.0001)
        #expect(last?.course?.lap == 1)
        #expect(abs(totalStepMeters(coursed.steps) - 2_500) < 0.001)
    }

    @Test func turnedWorkoutCarriesTheLegRoleToTheAnalysis() throws {
        let loop = profile([(1_000, 0), (1_000, 0.03), (1_000, -0.03), (7_000, 0)])
        let run = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem 8 km", totalMeters: 8_000,
            steps: [TrainerStep(kind: .steady, meters: 8_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(run, profile: loop, kind: .loop)
        let adjustment = TrainerEngine.courseAdjustment(coursed)
        let json = String(decoding: try JSONEncoder().encode(coursed.steps), as: UTF8.self)

        #expect(coursed.steps.map { $0.course?.kind } == [.flat, .climb, .descent, .flat, .flat, .climb, .descent, .flat])
        #expect(coursed.steps.map { $0.course?.role } == [.out, .out, .out, .out, .back, .back, .back, .back])
        #expect(adjustment?.targets.map(\.leg) == [.out, .out, .out, .out, .back, .back, .back, .back])
        #expect(adjustment?.targets.map(\.lap) == [0, 0, 0, 0, 1, 1, 1, 1])
        #expect(json.contains(#""role":"out""#) && json.contains(#""role":"back""#))
        #expect(try JSONDecoder().decode([TrainerStep].self, from: Data(json.utf8)) == coursed.steps)
    }

    @Test func fullLapsAreStoredWithoutTheLegRole() throws {
        let long = TrainerWorkout(
            day: day, kind: .long, title: "Longão 10 km", totalMeters: 10_000,
            steps: [TrainerStep(kind: .steady, meters: 10_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(long, profile: hillyLoop, kind: .loop)
        let adjustment = try #require(TrainerEngine.courseAdjustment(coursed))
        let steps = String(decoding: try JSONEncoder().encode(coursed.steps), as: UTF8.self)
        let targets = String(decoding: try JSONEncoder().encode(adjustment), as: UTF8.self)

        #expect(coursed.steps.allSatisfy { $0.course != nil && $0.course?.role == nil })
        #expect(adjustment.targets.allSatisfy { $0.leg == nil })
        #expect(!steps.contains("role"))
        #expect(!targets.contains("leg"))
        #expect(TrainerStepCourse(kind: .flat, grade: 0, lap: 0, role: .lap).role == nil)
    }

    @Test func stepCourseFromOldJSONHasNoLegRole() throws {
        let json = #"{"kind":"descent","grade":-0.03,"lap":1,"paceShift":-10}"#

        let course = try JSONDecoder().decode(TrainerStepCourse.self, from: Data(json.utf8))

        #expect(course == TrainerStepCourse(kind: .descent, grade: -0.03, lap: 1, paceShift: -10))
        #expect(course.role == nil)
    }

    @Test func pointToPointAlmostTheSizeOfTheCourseKeepsTheDirection() {
        let course = profile([(1_000, 0), (1_000, 0.03), (400, -0.03)])
        let run = TrainerWorkout(
            day: day, kind: .easy, title: "Rodagem 2 km", totalMeters: 2_000,
            steps: [TrainerStep(kind: .steady, meters: 2_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(run, profile: course, kind: .pointToPoint)

        #expect(coursed.steps.map { $0.course?.kind } == [.flat, .climb])
        #expect(near(coursed.steps.map(\.paceLow), [330, 330 + easyClimb(0.03)]))
        #expect(coursed.steps.map { $0.course?.role } == [.out, .out])
        #expect(coursed.steps.allSatisfy { $0.turnsAfter == nil })
        #expect(abs(totalStepMeters(coursed.steps) - 2_000) < 0.001)
    }

    @Test func pointToPointLongerThanTheCourseTurnsAtHalfAndMirrorsTheReturn() throws {
        let course = profile([(1_000, 0), (1_000, 0.03), (1_000, -0.03)])
        let run = TrainerWorkout(
            day: day, kind: .long, title: "Longão 4 km", totalMeters: 4_000,
            steps: [TrainerStep(kind: .steady, meters: 4_000, paceLow: 330, paceHigh: 350)], rationale: "r"
        )

        let coursed = TrainerEngine.coursed(run, profile: course, kind: .pointToPoint)
        let adjustment = TrainerEngine.courseAdjustment(coursed)

        #expect(coursed.steps.map { $0.course?.kind } == [.flat, .climb, .descent, .flat])
        #expect(near(coursed.steps.map(\.paceLow), [330, 330 + easyClimb(0.03), 320, 330]))
        #expect(coursed.steps.map { $0.course?.role } == [.out, .out, .back, .back])
        #expect(adjustment?.targets.map(\.leg) == [.out, .out, .back, .back])
        #expect(adjustment?.targets.map(\.lap) == [0, 0, 1, 1])
        #expect(abs(totalStepMeters(coursed.steps) - 4_000) < 0.001)
        let json = try JSONEncoder().encode(coursed.steps)
        #expect(try JSONDecoder().decode([TrainerStep].self, from: json) == coursed.steps)
    }
}
