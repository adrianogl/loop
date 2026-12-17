import Foundation
import Testing
@testable import loop

@Suite struct WorkoutFirstNoticeTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private let tolerance = WorkoutNoticeConstants.matchTolerance

    @Test func bodyWithDistanceShowsDistanceDurationAndPace() {
        #expect(WorkoutFirstNotice.body(distance: 10_200, duration: 2_712) == "10,2 km em 45:12 · 4:26/km. A nota chega em seguida.")
    }

    @Test func bodyOverAnHourUsesHoursInTheDuration() {
        #expect(WorkoutFirstNotice.body(distance: 21_100, duration: 5_700) == "21,1 km em 1:35:00 · 4:30/km. A nota chega em seguida.")
    }

    @Test func bodyWithoutDistanceShowsOnlyTheDuration() {
        #expect(WorkoutFirstNotice.body(distance: nil, duration: 2_712) == "45:12. A nota chega em seguida.")
        #expect(WorkoutFirstNotice.body(distance: 0, duration: 2_712) == "45:12. A nota chega em seguida.")
    }

    @Test func firstStageIdKeepsTheWorkoutNoticePrefix() {
        let id = WorkoutFirstNotice.id(start: start)
        #expect(id == "workout-finished-start-1800000000")
        #expect(NotificationPreferences.owns(.workoutFinish, id: id))
    }

    private func finalId(_ activityId: Int64, runStart: Date?, firstStageStarts: [Date], runStarts: [Date]) -> String {
        let first = WorkoutFirstNotice.firstStageStart(runStart: runStart, firstStageStarts: firstStageStarts, runStarts: runStarts, tolerance: tolerance)
        return WorkoutFirstNotice.finalId(activityId: activityId, firstStageStart: first)
    }

    private func run(_ id: Int64, start: Date, minutes: Double = 10) -> FinishedRun {
        FinishedRun(activityId: id, typeKey: "running", start: start, end: start.addingTimeInterval(minutes * 60))
    }

    @Test func finalNoticeReusesTheFirstStageIdForTheSameRun() {
        let garminStart = start.addingTimeInterval(4)
        let id = finalId(42, runStart: garminStart, firstStageStarts: [start.addingTimeInterval(-86_400), start], runStarts: [garminStart])
        #expect(id == WorkoutFirstNotice.id(start: start))
    }

    @Test func finalNoticeWithoutFirstStageKeepsTheActivityId() {
        #expect(finalId(42, runStart: start, firstStageStarts: [], runStarts: [start]) == "workout-finished-42")
        #expect(finalId(42, runStart: nil, firstStageStarts: [start], runStarts: [start]) == "workout-finished-42")
        #expect(finalId(42, runStart: start.addingTimeInterval(3_600), firstStageStarts: [start], runStarts: [start.addingTimeInterval(3_600)]) == "workout-finished-42")
    }

    @Test func warmUpAndRunEightMinutesApartEachKeepTheirOwnIdInEitherOrder() {
        let warmUp = start
        let main = start.addingTimeInterval(8 * 60)
        let garminWarmUp = warmUp.addingTimeInterval(3)
        let garminMain = main.addingTimeInterval(3)
        let runStarts = [garminWarmUp, garminMain]
        let both = [warmUp, main]

        let warmUpFirst = finalId(1, runStart: garminWarmUp, firstStageStarts: both, runStarts: runStarts)
        let mainAfter = finalId(2, runStart: garminMain, firstStageStarts: WorkoutFirstNotice.consume(warmUp, in: both), runStarts: runStarts)
        #expect(warmUpFirst == WorkoutFirstNotice.id(start: warmUp))
        #expect(mainAfter == WorkoutFirstNotice.id(start: main))

        let mainFirst = finalId(2, runStart: garminMain, firstStageStarts: both, runStarts: runStarts)
        let warmUpAfter = finalId(1, runStart: garminWarmUp, firstStageStarts: WorkoutFirstNotice.consume(main, in: both), runStarts: runStarts)
        #expect(mainFirst == WorkoutFirstNotice.id(start: main))
        #expect(warmUpAfter == WorkoutFirstNotice.id(start: warmUp))
    }

    @Test func warmUpWithoutFirstStageDoesNotTakeTheRunId() {
        let main = start.addingTimeInterval(8 * 60)
        let runStarts = [start.addingTimeInterval(3), main.addingTimeInterval(3)]
        #expect(finalId(1, runStart: runStarts[0], firstStageStarts: [main], runStarts: runStarts) == "workout-finished-1")
        #expect(finalId(2, runStart: runStarts[1], firstStageStarts: [main], runStarts: runStarts) == WorkoutFirstNotice.id(start: main))
    }

    @Test func consumedStartIsNotReusedByAnotherActivity() {
        let sent = WorkoutFirstNotice.consume(start, in: [start.addingTimeInterval(-86_400), start])
        #expect(sent == [start.addingTimeInterval(-86_400)])
        #expect(finalId(3, runStart: start.addingTimeInterval(60), firstStageStarts: sent, runStarts: [start.addingTimeInterval(60)]) == "workout-finished-3")
    }

    @Test func consumedStartDoesNotReopenTheFirstStageForTheSameRun() {
        let garmin = run(42, start: start.addingTimeInterval(3))
        let sent = WorkoutFirstNotice.consume(start, in: [start])
        #expect(!WorkoutFirstNotice.shouldSend(start: start, end: start.addingTimeInterval(600), sent: sent, runs: [garmin], notified: [42], tolerance: tolerance))
    }

    @Test func firstStageIsSentOncePerRun() {
        #expect(WorkoutFirstNotice.shouldSend(start: start, end: start.addingTimeInterval(600), sent: [], runs: [], notified: [], tolerance: tolerance))
        let sent = WorkoutFirstNotice.remember(start, in: [], limit: WorkoutNoticeConstants.notifiedLimit)
        #expect(!WorkoutFirstNotice.shouldSend(start: start, end: start.addingTimeInterval(600), sent: sent, runs: [], notified: [], tolerance: tolerance))
        #expect(WorkoutFirstNotice.shouldSend(start: start.addingTimeInterval(86_400), end: start.addingTimeInterval(86_400 + 600), sent: sent, runs: [], notified: [], tolerance: tolerance))
    }

    @Test func firstStageIsSkippedWhenTheFinalNoticeAlreadyWentOut() {
        #expect(!WorkoutFirstNotice.shouldSend(start: start, end: start.addingTimeInterval(600), sent: [], runs: [run(42, start: start.addingTimeInterval(5))], notified: [42], tolerance: tolerance))
    }

    @Test func notifiedWarmUpDoesNotBlockTheFirstStageOfTheNextRun() {
        let warmUp = run(1, start: start, minutes: 7)
        let main = start.addingTimeInterval(8 * 60)
        let mainEnd = main.addingTimeInterval(45 * 60)
        #expect(WorkoutFirstNotice.shouldSend(start: main, end: mainEnd, sent: [], runs: [warmUp], notified: [1], tolerance: tolerance))
        #expect(WorkoutFirstNotice.shouldSend(start: main, end: mainEnd, sent: [start], runs: [warmUp], notified: [1], tolerance: tolerance))
    }

    @Test func rememberKeepsOnlyTheMostRecentStarts() {
        let starts = (0..<3).map { start.addingTimeInterval(Double($0)) }
        #expect(WorkoutFirstNotice.remember(start.addingTimeInterval(10), in: starts, limit: 2) == [starts[2], start.addingTimeInterval(10)])
    }

    @Test func pendingWorkoutWithoutStartStillDecodes() throws {
        let legacy = #"[{"activityId":7,"end":0}]"#
        let items = try JSONDecoder().decode([PendingWorkout].self, from: Data(legacy.utf8))
        #expect(items == [PendingWorkout(activityId: 7, end: Date(timeIntervalSinceReferenceDate: 0))])
    }
}

@Suite struct WorkoutFirstNoticeInboxTests {
    @Test func finalNoticeReplacesTheFirstStageInTheInbox() throws {
        let defaults = try #require(UserDefaults(suiteName: "WorkoutFirstNoticeInboxTests.\(UUID().uuidString)"))
        let inbox = NoticeInboxStore(defaults: defaults)
        let id = WorkoutFirstNotice.id(start: Date(timeIntervalSince1970: 1_800_000_000))
        inbox.record(id: id, title: WorkoutNoticeConstants.firstStageTitle, text: "45:12. A nota chega em seguida.", link: DeepLinkConstants.workouts, at: nil)
        inbox.markRead(id: id)
        inbox.remove(id: id)
        inbox.record(id: id, title: "Rodagem · nota 90", text: "Final", link: DeepLink.workoutURL(42), at: nil)
        let entries = inbox.entries()
        #expect(entries.count == 1)
        #expect(entries.first?.title == "Rodagem · nota 90")
        #expect(entries.first?.isRead == false)
    }
}
