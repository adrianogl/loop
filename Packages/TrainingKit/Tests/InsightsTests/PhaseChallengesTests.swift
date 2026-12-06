import Foundation
import Testing
import TrainingCore
import WorkoutAnalysis
@testable import Insights

@Suite struct PhaseChallengesTests {
    private let plan = makePlan()

    private func before(_ id: Int64, days: Int, kind: RunKind, heartRate: Double? = nil, onTarget: Int? = nil, total: Int? = nil) -> TrainerRun {
        TrainerRun(
            activityId: id, day: monday.adding(days: -days), meters: 8_000, seconds: 2_800, kind: kind,
            averageHeartRate: heartRate, activeOnTarget: onTarget, activeTotal: total
        )
    }

    @Test func picksTheMostCommonMistakeBeforeThePhase() throws {
        let runs = [
            before(1, days: 3, kind: .tempo, onTarget: 3, total: 5),
            before(2, days: 10, kind: .intervals, onTarget: 4, total: 6),
            before(3, days: 17, kind: .tempo, onTarget: 2, total: 4),
            before(4, days: 5, kind: .easy, heartRate: 160),
        ]
        let state = PhaseChallenges.state(plan: plan, history: TrainerHistory(runs: runs), today: monday, heartRateCeiling: 150, completed: [])
        let challenge = try #require(state.current)

        #expect(challenge.kind == .qualityOnTarget)
        #expect(challenge.evidence == PhaseChallengeEvidence(flagged: 3, total: 3))
        #expect(challenge.daysLeft == 7)
        #expect(challenge.ticks.allSatisfy { $0.state == .pending })
    }

    @Test func easyHeartRateNeedsAZoneCeiling() {
        let runs = (1...4).map { before(Int64($0), days: $0 * 3, kind: .easy, heartRate: 160) }

        let withZones = PhaseChallenges.state(plan: plan, history: TrainerHistory(runs: runs), today: monday, heartRateCeiling: 150, completed: [])
        let withoutZones = PhaseChallenges.state(plan: plan, history: TrainerHistory(runs: runs), today: monday, heartRateCeiling: nil, completed: [])

        #expect(withZones.current?.kind == .easyHeartRate)
        #expect(withZones.current?.heartRateCeiling == 150)
        #expect(withoutZones.current == nil)
    }

    @Test func noMistakesNoChallenge() {
        let runs = [before(1, days: 3, kind: .tempo, onTarget: 5, total: 5)]

        #expect(PhaseChallenges.state(plan: plan, history: TrainerHistory(runs: runs), today: monday, heartRateCeiling: 150, completed: []).current == nil)
    }

    @Test func outsideThePlanNoChallenge() {
        let runs = [before(1, days: 3, kind: .tempo, onTarget: 3, total: 5)]

        #expect(PhaseChallenges.state(plan: plan, history: TrainerHistory(runs: runs), today: monday.adding(days: -7), heartRateCeiling: nil, completed: []).current == nil)
    }

    @Test func meetingItSwitchesToTheNextMistake() throws {
        try #require(plan.weeks[0].phase == plan.weeks[1].phase)
        let previous = [
            before(1, days: 3, kind: .tempo, onTarget: 3, total: 5),
            before(2, days: 10, kind: .intervals, onTarget: 4, total: 6),
            before(3, days: 4, kind: .easy, heartRate: 160),
        ]
        let week = history(plan, done: 1).runs.filter { $0.day < monday.adding(days: 7) }
        let state = PhaseChallenges.state(
            plan: plan, history: TrainerHistory(runs: previous + week), today: monday.adding(days: 7), heartRateCeiling: 150, completed: []
        )

        #expect(state.completed.contains { $0.hasSuffix("|qualityOnTarget") })
        #expect(state.current?.kind == .easyHeartRate)
    }

    @Test func replayIsTheSameOnEveryRefreshAndDevice() throws {
        let previous = [
            before(1, days: 3, kind: .tempo, onTarget: 3, total: 5),
            before(2, days: 10, kind: .intervals, onTarget: 4, total: 6),
            before(3, days: 4, kind: .easy, heartRate: 160),
        ]
        let week = history(plan, done: 1).runs.filter { $0.day < monday.adding(days: 7) }
        let history = TrainerHistory(runs: previous + week)
        let today = monday.adding(days: 7)

        let first = PhaseChallenges.state(plan: plan, history: history, today: today, heartRateCeiling: 150, completed: [])
        let second = PhaseChallenges.state(plan: plan, history: history, today: today, heartRateCeiling: 150, completed: first.completed)
        let otherDevice = PhaseChallenges.state(plan: plan, history: history, today: today, heartRateCeiling: 150, completed: [])
        let stale = try #require(first.current?.key)
        let withStale = PhaseChallenges.state(plan: plan, history: history, today: today, heartRateCeiling: 150, completed: first.completed.union([stale]))

        #expect(second.current == first.current)
        #expect(second.completed == first.completed)
        #expect(otherDevice.current == first.current)
        #expect(otherDevice.completed == first.completed)
        #expect(withStale.current == first.current)
    }

    @Test func tickFollowsTheWorkoutResult() throws {
        let easy = try #require(plan.workouts.filter { $0.kind == .easy && $0.day.isoWeekStart == monday }.min { $0.day < $1.day })
        let runs = [
            before(1, days: 3, kind: .easy, heartRate: 160),
            TrainerRun(activityId: 9, day: easy.day, meters: easy.totalMeters, seconds: 3_000, kind: .easy, averageHeartRate: 148),
        ]
        let state = PhaseChallenges.state(plan: plan, history: TrainerHistory(runs: runs), today: easy.day.adding(days: 1), heartRateCeiling: 150, completed: [])
        let tick = try #require(state.current?.ticks.first { $0.day == easy.day })

        #expect(tick.state == .done)
        #expect(tick.heartRate == 148)
        #expect(tick.activityId == 9)
    }
}
