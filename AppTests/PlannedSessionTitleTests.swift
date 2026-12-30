import GarminAPI
import Insights
import Testing
import LoopCore
import WorkoutAnalysis
@testable import loop

struct PlannedSessionTitleTests {
    private let day = Day(year: 2026, month: 11, day: 19)

    private func workout(_ kind: TrainerDayKind, _ title: String, _ meters: Double, variant: TrainerVariant? = nil) -> TrainerWorkout {
        TrainerWorkout(day: day, kind: kind, title: title, totalMeters: meters, steps: [], rationale: "", variant: variant)
    }

    @Test func trainerSessionsShowOnlyTheWorkoutName() {
        let cases: [(TrainerWorkout, String)] = [
            (workout(.vo2max, "VO2 máx pirâmide 2 × 1,5 km + 2 × 1 km", 9_000), "VO2 máx"),
            (workout(.threshold, "Limiar progressivo 3 × 2 km", 9_000, variant: .progressiveThreshold), "Limiar progressivo"),
            (workout(.long, "Longão 19 km com 3 × 3 km no ritmo da meia", 19_000, variant: .racePaceLong), "Longão"),
            (workout(.easy, "Média-longa 14 km", 14_000, variant: .mediumLong), "Média-longa"),
        ]
        for (trainer, expected) in cases {
            #expect(PlannedSessions.merge(garmin: [], trainer: [trainer]).first?.title == expected)
        }
    }

    @Test func recoveryLineAddsTheDistanceToTheShortTitle() {
        let session = PlannedSessions.merge(garmin: [], trainer: [workout(.vo2max, "VO2 máx pirâmide 2 × 1,5 km + 2 × 1 km", 9_000)])[0]
        let next = RecoveryNext(title: session.title, kind: session.kind, kilometers: session.kilometers, start: .now, hoursFromReady: 0, status: .recovered)
        #expect(RecoveryText.name(next) == "VO2 máx 9 km")
    }

    @Test func titleDecidesTheTypeOfASentWorkout() {
        let fartlek = workout(.optionalEasy, "Fartlek 8 km", 8_000)
        let mediumLong = workout(.easy, "Média-longa 14 km", 14_000, variant: .mediumLong)

        for ids in [Set<Int64>(), [7]] {
            #expect(PlannedSessions.merge(garmin: [sent(fartlek)], trainer: [fartlek], splitByCourse: ids).map(\.kind) == [.intervals])
            #expect(PlannedSessions.merge(garmin: [sent(mediumLong)], trainer: [mediumLong], splitByCourse: ids).map(\.kind) == [.easy])
        }
    }

    @Test func racePaceIsAWorkoutAndMediumLongIsAnEasyRun() {
        #expect(SessionKind(title: "Ritmo de prova 11 km") == .threshold)
        #expect(SessionKind(title: "Ritmo específico 13 km") == .threshold)
        #expect(SessionKind(title: "Pace-alvo 11 km") == .intervals)
        #expect(SessionKind(title: "Média-longa 14 km") == .easy)
        #expect(SessionKind(title: "Longão 20 km") == .long)
        #expect(SessionKind(title: "Prova 10 km") == .race)
    }

    @Test func easyRunSplitByTheCourseIsNotIntervals() {
        let easy = workout(.easy, "Rodagem 10 km", 10_000)

        #expect(PlannedSessions.merge(garmin: [sent(easy, blocks: 3)], trainer: [easy], splitByCourse: [7]).map(\.kind) == [.easy])
    }

    @Test func workoutWithoutACourseKeepsTheTypeOfItsSteps() {
        let easy = workout(.easy, "Rodagem 10 km", 10_000)

        #expect(PlannedSessions.merge(garmin: [sent(easy)], trainer: [easy]).map(\.kind) == [.easy])
        #expect(PlannedSessions.merge(garmin: [sent(easy, blocks: 3)], trainer: [easy]).map(\.kind) == [.intervals])
        #expect(PlannedSessions.merge(garmin: [sent(easy, blocks: 3)], trainer: [easy], splitByCourse: [8]).map(\.kind) == [.intervals])
    }

    @Test func onlyRunsWithCourseTargetsCountAsSplit() {
        let target = CourseTarget(startMeters: 0, meters: 1_000, terrain: .climb, grade: 0.03, lap: 0, paceShift: 16)
        func record(_ id: Int64, targets: CourseAdjustment?) -> TrainerSentRecord {
            TrainerSentRecord(workoutId: id, signature: "x", day: day.iso, kind: .run, courseId: "c", courseTargets: targets)
        }
        let records = ["a": record(7, targets: CourseAdjustment(targets: [target])), "b": record(8, targets: nil)]

        #expect(PlannedSessions.splitByCourse(records) == [7])
    }

    private func sent(_ workout: TrainerWorkout, blocks: Int = 1) -> PlannedWorkout {
        let steps = (0..<blocks).map { index in
            let fastest = 300 + Double(index) * 10
            return PlannedStep(kind: .active, meters: workout.totalMeters / Double(blocks), target: .pace(fastest: fastest, slowest: fastest + 14))
        }
        return PlannedWorkout(
            id: 7, day: workout.day.iso, title: workout.title, estimatedSeconds: nil, estimatedMeters: workout.totalMeters,
            steps: steps
        )
    }
}
