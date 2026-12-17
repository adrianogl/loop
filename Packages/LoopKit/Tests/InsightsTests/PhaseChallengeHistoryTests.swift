import Foundation
import Testing
import LoopCore
import WorkoutAnalysis
@testable import Insights

@Suite struct PhaseChallengeHistoryTests {
    private let plan = makePlan()
    private let previous = [
        TrainerRun(activityId: 1, day: monday.adding(days: -3), meters: 8_000, seconds: 2_800, kind: .easy, averageHeartRate: 160),
        TrainerRun(activityId: 2, day: monday.adding(days: -10), meters: 8_000, seconds: 2_800, kind: .easy, averageHeartRate: 158),
    ]

    private func current(_ history: TrainerHistory, today: Day) throws -> PhaseChallenge {
        try #require(PhaseChallenges.state(plan: plan, history: history, today: today, heartRateCeiling: 150, completed: []).current)
    }

    private func week(_ offset: Int, done: Bool, closed: Bool = true) -> PhaseChallengeWeek {
        let start = monday.adding(days: offset * 7)
        let ticks = [
            PhaseChallengeTick(day: start, state: .done, heartRate: 148, activityId: 1),
            PhaseChallengeTick(day: start.adding(days: 2), state: done ? .done : .failed, heartRate: nil, activityId: nil),
        ]
        return PhaseChallengeWeek(
            key: "k\(offset)", weekStart: start, weekIndex: offset + 1, phase: .base, kind: .easyHeartRate, heartRateCeiling: 150,
            evidence: PhaseChallengeEvidence(flagged: 2, total: 3), ticks: ticks, isClosed: closed, recordedAt: now
        )
    }

    @Test func recordsTheCurrentWeekOnceWhileItRuns() throws {
        let history = TrainerHistory(runs: previous)
        let challenge = try current(history, today: monday.adding(days: 1))

        let first = PhaseChallengeHistory.recording([], current: challenge, plan: plan, history: history, today: monday.adding(days: 1), now: now)
        let second = PhaseChallengeHistory.recording(first, current: challenge, plan: plan, history: history, today: monday.adding(days: 1), now: now.addingTimeInterval(3_600))
        let recorded = try #require(first.first)

        #expect(first.count == 1)
        #expect(recorded.weekStart == monday)
        #expect(recorded.weekIndex == plan.weeks.first { $0.start == monday }?.index)
        #expect(recorded.kind == .easyHeartRate)
        #expect(!recorded.isClosed)
        #expect(second == first)
        #expect(PhaseChallengeHistory.tally(second) == PhaseChallengeTally(done: 0, missed: 0, streak: 0))
    }

    @Test func closesTheWeekWhenItEnds() throws {
        let history = TrainerHistory(runs: previous)
        let challenge = try current(history, today: monday)
        let open = PhaseChallengeHistory.recording([], current: challenge, plan: plan, history: history, today: monday, now: now)

        let closed = PhaseChallengeHistory.recording(open, current: nil, plan: plan, history: history, today: monday.adding(days: 7), now: now)
        let week = try #require(closed.first)

        #expect(week.isClosed)
        #expect(!week.ticks.isEmpty)
        #expect(week.ticks.allSatisfy { $0.state == .failed })
        #expect(PhaseChallengeHistory.tally(closed) == PhaseChallengeTally(done: 0, missed: 1, streak: 0))
        #expect(PhaseChallengeHistory.recording(closed, current: nil, plan: plan, history: history, today: monday.adding(days: 8), now: now.addingTimeInterval(60)) == closed)
    }

    @Test func lateRunCountsUntilTheGraceEnds() throws {
        let easy = try #require(plan.workouts.filter { $0.kind == .easy && $0.day.isoWeekStart == monday }.sorted { $0.day < $1.day })
        let challenge = try current(TrainerHistory(runs: previous), today: monday)
        let open = PhaseChallengeHistory.recording([], current: challenge, plan: plan, history: TrainerHistory(runs: previous), today: monday, now: now)
        let missed = PhaseChallengeHistory.recording(open, current: nil, plan: plan, history: TrainerHistory(runs: previous), today: monday.adding(days: 7), now: now)
        let late = TrainerHistory(runs: previous + easy.enumerated().map { offset, workout in
            TrainerRun(activityId: Int64(50 + offset), day: workout.day, meters: workout.totalMeters, seconds: 3_000, kind: .easy, averageHeartRate: 145)
        })

        let withinGrace = PhaseChallengeHistory.recording(missed, current: nil, plan: plan, history: late, today: monday.adding(days: 10), now: now)
        let afterGrace = PhaseChallengeHistory.recording(missed, current: nil, plan: plan, history: late, today: monday.adding(days: 15), now: now)

        #expect(withinGrace.first?.isDone == true)
        #expect(afterGrace == missed)
    }

    @Test func tallyCountsClosedWeeksAndTheLatestStreak() {
        let weeks = [week(0, done: true), week(1, done: false), week(2, done: true), week(3, done: true), week(4, done: true, closed: false)]

        #expect(PhaseChallengeHistory.tally(weeks) == PhaseChallengeTally(done: 3, missed: 1, streak: 2))
        #expect(PhaseChallengeHistory.tally([week(0, done: true), week(1, done: false)]) == PhaseChallengeTally(done: 1, missed: 1, streak: 0))
    }

    private func copy(_ week: PhaseChallengeWeek, ticks: [PhaseChallengeTick]? = nil, closed: Bool? = nil, at date: Date) -> PhaseChallengeWeek {
        PhaseChallengeWeek(
            key: week.key, weekStart: week.weekStart, weekIndex: week.weekIndex, phase: week.phase, kind: week.kind,
            heartRateCeiling: week.heartRateCeiling, evidence: week.evidence, ticks: ticks ?? week.ticks, isClosed: closed ?? week.isClosed, recordedAt: date
        )
    }

    @Test func mergeKeepsTheDoneTicksWhateverTheOrderAndTime() {
        let done = week(0, done: true)
        let lateMissed = copy(week(0, done: false), at: now.addingTimeInterval(3_600))
        let open = week(1, done: true, closed: false)
        let closedMissed = week(1, done: false)

        let merged = PhaseChallengeHistory.merged([lateMissed, done, closedMissed, open])

        #expect(merged == PhaseChallengeHistory.merged([open, closedMissed, done, lateMissed]))
        #expect(merged.map(\.isDone) == [true, true])
        #expect(merged.map(\.isClosed) == [true, true])
        #expect(merged[0].recordedAt == lateMissed.recordedAt)
    }

    @Test func partialHistoryNeverDowngradesADoneTick() throws {
        let easy = try #require(plan.workouts.filter { $0.kind == .easy && $0.day.isoWeekStart == monday }.sorted { $0.day < $1.day })
        let challenge = try current(TrainerHistory(runs: previous), today: monday)
        let open = PhaseChallengeHistory.recording([], current: challenge, plan: plan, history: TrainerHistory(runs: previous), today: monday, now: now)
        let full = TrainerHistory(runs: previous + easy.enumerated().map { offset, workout in
            TrainerRun(activityId: Int64(50 + offset), day: workout.day, meters: workout.totalMeters, seconds: 3_000, kind: .easy, averageHeartRate: 145)
        })
        let done = PhaseChallengeHistory.recording(open, current: nil, plan: plan, history: full, today: monday.adding(days: 7), now: now)

        let partial = PhaseChallengeHistory.recording(done, current: nil, plan: plan, history: TrainerHistory(runs: previous), today: monday.adding(days: 8), now: now.addingTimeInterval(60))

        #expect(done.first?.isDone == true)
        #expect(partial == done)
    }

    @Test func openWeekOutOfThePlanIsDropped() throws {
        let challenge = try current(TrainerHistory(runs: previous), today: monday)
        let open = PhaseChallengeHistory.recording([], current: challenge, plan: plan, history: TrainerHistory(runs: previous), today: monday, now: now)
        var other = plan
        other.weeks = plan.weeks.filter { $0.start != monday }
        let closedElsewhere = [week(-3, done: true)]

        let withoutWeek = PhaseChallengeHistory.recording(open + closedElsewhere, current: nil, plan: other, history: TrainerHistory(runs: previous), today: monday.adding(days: 7), now: now)
        let withoutPlan = PhaseChallengeHistory.recording(open, current: nil, plan: nil, history: TrainerHistory(runs: previous), today: monday.adding(days: 7), now: now)

        #expect(withoutWeek == closedElsewhere)
        #expect(withoutPlan.isEmpty)
        #expect(PhaseChallengeHistory.tally(withoutWeek) == PhaseChallengeTally(done: 1, missed: 0, streak: 1))
    }

    @Test func weekWithoutTicksIsIgnored() {
        let empty = copy(week(1, done: false), ticks: [], at: now)
        let weeks = [week(0, done: true), empty]

        #expect(PhaseChallengeHistory.tally(weeks) == PhaseChallengeTally(done: 1, missed: 0, streak: 1))
        #expect(PhaseChallengeHistory.closed(weeks).map(\.weekStart) == [monday])
    }

    @Test func weekSurvivesEncoding() throws {
        let original = week(2, done: true)
        let decoded = try JSONDecoder().decode(PhaseChallengeWeek.self, from: JSONEncoder().encode(original))

        #expect(decoded == original)
        #expect(decoded.challenge.ticks == original.ticks)
    }
}
