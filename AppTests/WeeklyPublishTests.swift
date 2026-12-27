import Foundation
import Insights
import RemoteSync
import Testing
import LoopCore
@testable import loop

@Suite struct WeeklyPublishTests {
    private let closed = Day(iso: "2026-11-23")!
    private let next = Day(iso: "2026-11-30")!

    private func record(_ day: Day, kind: TrainerSendKind = .strength) -> TrainerSentRecord {
        TrainerSentRecord(workoutId: 1, signature: "x", day: day.iso, kind: kind)
    }

    @Test func windowBeforePublicationIsTheCurrentWeek() {
        let thursday = closed.adding(days: 3)
        #expect(TrainerSendWindow.weekStart(today: thursday, published: nil) == closed)
        #expect(TrainerSendWindow.lastDay(today: thursday, published: closed) == closed.adding(days: 6))
        #expect(TrainerSendWindow.lastDay(today: thursday, published: Day(iso: "2026-11-16")!) == closed.adding(days: 6))
    }

    @Test func windowAfterPublicationIsTheNextWeek() {
        let saturday = closed.adding(days: 5)
        #expect(TrainerSendWindow.weekStart(today: saturday, published: next) == next)
        #expect(TrainerSendWindow.lastDay(today: saturday, published: next) == next.adding(days: 6))
        #expect(TrainerSendWindow.weekStart(today: next, published: next) == next)
    }

    @Test func sundayShowsOnlyWithAWorkout() {
        #expect(TrainerSendWindow.shownLast(weekStart: next, days: [next, next.adding(days: 5)]) == next.adding(days: 5))
        #expect(TrainerSendWindow.shownLast(weekStart: next, days: [next.adding(days: 6)]) == next.adding(days: 6))
    }

    @Test func mfitWithoutEndStopsAtTheWindow() {
        let today = closed.adding(days: 2)
        let windowLast = closed.adding(days: 6)
        #expect(TrainerSendWindow.mfitLast(programEnd: today.adding(days: TrainerSendConstants.mfitDaysWithoutEnd), windowLast: windowLast) == windowLast)
        #expect(TrainerSendWindow.mfitLast(programEnd: today.adding(days: 1), windowLast: windowLast) == today.adding(days: 1))
    }

    @Test func staleReachesEveryRecordBeyondTheWindow() {
        let windowLast = closed.adding(days: 6)
        let far = Day(iso: "2027-02-01")!
        let last = TrainerSendWindow.staleLast(windowLast: windowLast, recordDays: [closed, far])
        #expect(last == far)
        let records = ["strength|a": record(far), "mfit|b": record(next), "strength|c": record(closed.adding(days: 4))]
        let stale = TrainerSendBuilder.stale(records: records, current: ["strength|c"], kinds: [.strength], from: closed.adding(days: 2), through: last)
        #expect(stale.map(\.day) == [next.iso, far.iso])
    }

    @Test func pastDaysOfThePublishedWeekStayUntilTheNextPublication() {
        let wednesday = closed.adding(days: 2)
        let records = [
            "run|old": record(closed.adding(days: -2), kind: .run), "run|a": record(closed, kind: .run),
            "mfit|b": record(closed.adding(days: 1)), "strength|far": record(next.adding(days: 3)),
        ]
        let first = TrainerSendWindow.keptFrom(today: wednesday, weekStart: closed)
        #expect(first == closed)
        let outside = TrainerSendWindow.outside(records, before: first, last: closed.adding(days: 6), protectedAfter: nil)
        #expect(outside.map(\.key) == ["run|old", "strength|far"])
    }

    @Test func afterPublicationThePastOfTheClosedWeekLeavesOfAnyKind() {
        let saturday = closed.adding(days: 5)
        let records = [
            "run|a": record(closed, kind: .run), "mfit|b": record(closed.adding(days: 4)), "strength|c": record(saturday),
            "strength|d": record(next.adding(days: 6)), "run|e": record(next.adding(days: 7), kind: .run),
        ]
        let first = TrainerSendWindow.keptFrom(today: saturday, weekStart: next)
        #expect(first == saturday)
        let outside = TrainerSendWindow.outside(records, before: first, last: next.adding(days: 6), protectedAfter: nil)
        #expect(outside.map(\.key) == ["run|a", "mfit|b", "run|e"])
    }

    @Test func iPadNeverDeletesAfterTheCurrentSunday() {
        let today = closed.adding(days: 2)
        let sunday = closed.adding(days: 6)
        let records = ["run|a": record(closed, kind: .run), "strength|b": record(next.adding(days: 1))]
        let outside = TrainerSendWindow.outside(records, before: today, last: sunday, protectedAfter: sunday)
        #expect(outside.map(\.key) == ["run|a"])
        #expect(TrainerSendWindow.deletable(sunday, protectedAfter: sunday))
        #expect(!TrainerSendWindow.deletable(next, protectedAfter: sunday))
    }

    @Test func staleAndOutsideJoinWithoutDuplicates() {
        let a = (key: "run|a", record: record(closed, kind: .run))
        let b = (key: "mfit|b", record: record(next))
        #expect(TrainerSendWindow.union([b], [a, b]).map(\.key) == ["run|a", "mfit|b"])
    }

    @Test func sendSheetLabelStartsToday() {
        let saturday = closed.adding(days: 5)
        #expect(TrainerSendText.windowLabel(first: saturday, last: next.adding(days: 5)) == "Semana no relógio: sáb 28/11 a sáb 05/12")
    }

    @Test func saturdayPublishesWhenTheLongIsSynced() {
        let saturday = closed.adding(days: 5)
        let decision = WeeklyPublishRule.decide(today: saturday, hour: 9, published: nil, runDone: { $0 == saturday })
        #expect(decision == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .long))
    }

    @Test func saturdayWaitsUntilEightPM() {
        let saturday = closed.adding(days: 5)
        #expect(WeeklyPublishRule.decide(today: saturday, hour: 19, published: closed, runDone: { _ in false }) == nil)
        #expect(WeeklyPublishRule.decide(today: saturday, hour: 20, published: closed, runDone: { _ in false })?.trigger == .time)
    }

    @Test func weekEndedByHandPublishesAtOnceAndOnlyOnce() {
        let friday = closed.adding(days: 4)
        let decide = { (published: Day?) in
            WeeklyPublishRule.decide(today: friday, hour: 9, published: published, runDone: { _ in false }, endedByHand: { $0 == closed })
        }
        #expect(decide(closed) == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .manual))
        #expect(decide(next) == nil)
    }

    @Test func alreadyPublishedWeekDoesNotPublishAgain() {
        let saturday = closed.adding(days: 5)
        #expect(WeeklyPublishRule.decide(today: saturday, hour: 21, published: next, runDone: { _ in true }) == nil)
        #expect(WeeklyPublishRule.decide(today: saturday.adding(days: 1), hour: 9, published: next, runDone: { _ in true }) == nil)
        #expect(WeeklyPublishRule.decide(today: next, hour: 9, published: next, runDone: { _ in true }) == nil)
    }

    @Test func lateRunOnSundayOrMondayStillPublishes() {
        let sunday = closed.adding(days: 6)
        #expect(WeeklyPublishRule.decide(today: sunday, hour: 8, published: nil, runDone: { _ in false })
            == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time))
        #expect(WeeklyPublishRule.decide(today: next, hour: 7, published: closed, runDone: { _ in true })
            == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .long))
        #expect(TrainerSendWindow.weekStart(today: next, published: next) == next)
    }

    @Test func postponedLongMovesTheTriggerToSunday() {
        let saturday = closed.adding(days: 5)
        let sunday = closed.adding(days: 6)
        let postponed = { (week: Day) in week == closed ? WeeklyPublishLastRun(day: week.firstDay(onISOWeekday: WeeklyPublishConstants.saturdayISOWeekday).adding(days: 1), isLong: true, postponed: true) : WeeklyPublishRule.lastRun(plan: nil, closed: week) }
        let decide = { (today: Day, hour: Int, done: Set<Day>) in
            WeeklyPublishRule.decide(today: today, hour: hour, published: closed, runDone: { done.contains($0) }, lastRun: postponed)
        }

        #expect(decide(saturday, 9, [saturday]) == nil)
        #expect(decide(saturday, 21, []) == nil)
        #expect(decide(sunday, 9, []) == nil)
        #expect(decide(sunday, 9, [sunday]) == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .long))
        #expect(decide(sunday, 20, []) == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time))
        #expect(decide(next, 7, []) == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time))
    }

    @Test func postponeInAnotherWeekKeepsSaturday() {
        let saturday = closed.adding(days: 5)
        let otherWeek = { (week: Day) in week == next ? WeeklyPublishLastRun(day: week.firstDay(onISOWeekday: WeeklyPublishConstants.saturdayISOWeekday).adding(days: 1), isLong: true, postponed: true) : WeeklyPublishRule.lastRun(plan: nil, closed: week) }

        #expect(WeeklyPublishRule.decide(today: saturday, hour: 9, published: closed, runDone: { $0 == saturday }, lastRun: otherWeek)
            == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .long))
        #expect(WeeklyPublishRule.decide(today: saturday, hour: 20, published: closed, runDone: { _ in false }, lastRun: otherWeek)?.trigger == .time)
    }

    @Test func midweekNeverPublishesAfterTheFirstTime() {
        for offset in 1...4 {
            #expect(WeeklyPublishRule.decide(today: next.adding(days: offset), hour: 21, published: next, runDone: { _ in true }) == nil)
        }
    }

    @Test func firstRunPublishesTheCurrentWeekOnAnyDay() {
        for offset in 0...4 {
            #expect(WeeklyPublishRule.decide(today: next.adding(days: offset), hour: 10, published: nil, runDone: { _ in false })
                == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time))
        }
        #expect(WeeklyPublishRule.decide(today: next.adding(days: 5), hour: 10, published: nil, runDone: { _ in false })
            == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time))
        #expect(WeeklyPublishRule.decide(today: next.adding(days: 5), hour: 20, published: nil, runDone: { _ in false })?.nextStart == next.adding(days: 7))
    }

    @Test func runCountsOnlyOnAPlannedRunDayOrWithoutPlan() {
        #expect(WeeklyPublishRule.runDone(planned: .long, hasRunPlan: true, runMeters: [15_800]))
        #expect(WeeklyPublishRule.runDone(planned: .easy, hasRunPlan: true, runMeters: [8_000]))
        #expect(WeeklyPublishRule.runDone(planned: .optionalEasy, hasRunPlan: true, runMeters: [5_000]))
        #expect(!WeeklyPublishRule.runDone(planned: .off, hasRunPlan: true, runMeters: [8_000]))
        #expect(!WeeklyPublishRule.runDone(planned: nil, hasRunPlan: true, runMeters: [8_000]))
        #expect(!WeeklyPublishRule.runDone(planned: .long, hasRunPlan: true, runMeters: []))
        #expect(WeeklyPublishRule.runDone(planned: nil, hasRunPlan: false, runMeters: [5_000, 18_000]))
        #expect(!WeeklyPublishRule.runDone(planned: nil, hasRunPlan: false, runMeters: []))
    }

    @Test func reasonOnlyWhenTheWeekChanged() {
        let unchanged = TrainerVersion(
            number: 4, createdAt: .now, trigger: .weekEnded(2), summary: "Semana 2 fechada.",
            changes: [TrainerChange(kind: .unchanged, title: "Sem mudança", reason: "")]
        )
        let changed = TrainerVersion(
            number: 5, createdAt: .now, trigger: .weekEnded(2), summary: "O longão repete a etapa 1.",
            changes: [TrainerChange(kind: .changed, title: "Longão", reason: "")]
        )
        #expect(WeeklyEmailBuilder.reason(unchanged) == nil)
        #expect(WeeklyEmailBuilder.reason(changed) == "O longão repete a etapa 1.")
        #expect(WeeklyEmailBuilder.reason(nil) == nil)
    }

    @Test func noticeTexts() {
        #expect(WeeklyPublishText.noticeTitle(index: 3, count: 9) == "Semana 3 no relógio")
        #expect(WeeklyPublishText.noticeTitle(index: nil, count: 0) == "Semana nova publicada")
        #expect(WeeklyPublishText.noticeBody(count: 9, first: next, last: next.adding(days: 5), closedIndex: 2, doneKm: 66.6, plannedKm: 68, email: true)
            == "9 treinos de seg a sáb. A semana 2 fechou com 66,6 de 68 km. Resumo no seu e-mail.")
        #expect(WeeklyPublishText.noticeBody(count: 1, first: next, last: next.adding(days: 6), closedIndex: nil, doneKm: 40, plannedKm: nil, email: false)
            == "1 treino de seg a dom. A semana passada fechou com 40 km.")
        #expect(WeeklyPublishText.noticeBody(count: 0, first: next, last: next.adding(days: 5), closedIndex: 2, doneKm: 12.34, plannedKm: 20, email: false)
            == "A semana 2 fechou com 12,3 de 20 km.")
    }

    @Test func labelsAcrossMonths() {
        #expect(WeeklyPublishText.weekLabel(index: nil, first: next, last: next.adding(days: 6)) == "Semana 30/11 a 06/12")
        #expect(WeeklyPublishText.cardRange(next, next.adding(days: 5)) == "seg 30/11 a sáb 05/12")
    }

    @Test func emailRetriesOnlyOnNetworkOrServerFailure() {
        #expect(WeeklyEmailBuilder.outcome(status: nil) == .retry)
        #expect(WeeklyEmailBuilder.outcome(status: 502) == .retry)
        #expect(WeeklyEmailBuilder.outcome(status: 200) == .done)
        #expect(WeeklyEmailBuilder.outcome(status: 400) == .drop)
        #expect(WeeklyEmailBuilder.outcome(status: 200, body: Data(#"{"sent":false,"reason":"unverified"}"#.utf8)) == .unverified)
        #expect(WeeklyEmailBuilder.outcome(status: 200, body: Data(#"{"sent":false,"reason":"already_sent"}"#.utf8)) == .done)
        #expect(WeeklyEmailBuilder.outcome(status: 401) == .unauthorized)
        #expect(WeeklyEmailBuilder.outcome(status: 200, body: Data(#"{"sent":false,"reason":"disabled"}"#.utf8)) == .disabled)
        let pending = WeeklyPendingEmail(week: next.iso, closed: closed.iso, trigger: .time, publishedAt: .now)
        #expect(WeeklyPublishStore.keepsPending(pending, today: next.adding(days: 3)))
        #expect(!WeeklyPublishStore.keepsPending(pending, today: next.adding(days: 7)))
    }

    @Test func emailPreferenceTravelsAsPlainText() throws {
        let defaults = try #require(UserDefaults(suiteName: "weekly-email-\(UUID().uuidString)"))
        let store = WeeklyEmailSyncStore(defaults: defaults)
        #expect(store.pendingBlobs().isEmpty)
        WeeklyEmailPreference(defaults: defaults, now: { Date(timeIntervalSince1970: 100) }).set(false)
        let blob = try #require(store.pendingBlobs().first)
        #expect(blob.id == "weeklyEmail")
        #expect(String(data: blob.data, encoding: .utf8) == "false")
        store.markBlobsPushed([blob])
        #expect(store.pendingBlobs().isEmpty)
        #expect(store.apply(RemoteBlob(id: "weeklyEmail", data: Data("true".utf8), updatedAt: Date(timeIntervalSince1970: 200))))
        #expect(WeeklyEmailPreference(defaults: defaults).isEnabled)
    }

    @Test func unauthorizedPausesUntilTheTokenChanges() throws {
        let defaults = try #require(UserDefaults(suiteName: "weekly-pause-\(UUID().uuidString)"))
        let store = WeeklyPublishStore(defaults: defaults)
        #expect(!store.isEmailPaused(token: "a"))
        store.pauseEmail(token: "a")
        #expect(store.isEmailPaused(token: "a"))
        #expect(!store.isEmailPaused(token: "b"))
    }

    @Test func pendingEmailSurvivesWithoutBody() throws {
        let defaults = try #require(UserDefaults(suiteName: "weekly-pending-\(UUID().uuidString)"))
        let store = WeeklyPublishStore(defaults: defaults)
        store.markPublished(next)
        store.savePending(WeeklyPendingEmail(week: next.iso, closed: closed.iso, trigger: .long, publishedAt: Date(timeIntervalSince1970: 0)))
        let pending = try #require(store.pendingEmail())
        #expect(pending.body == nil)
        #expect(pending.closed == closed.iso)
        #expect(store.publishedWeek() == next)
    }

    @Test func closedWeekPlannedGoesToTheCache() throws {
        let defaults = try #require(UserDefaults(suiteName: "weekly-cache-\(UUID().uuidString)"))
        WeeklyPublishStore(defaults: defaults).cachePlanned(week: closed, km: 68)
        let cache = defaults.dictionary(forKey: AppConstants.plannedWeeksDefaultsKey) as? [String: Double]
        #expect(cache?[closed.iso] == 68)
    }

    @Test func plannedWeeksPreferThePlanThenTheCacheOverWhatIsLeftOnGarmin() {
        let previous = closed.adding(days: -7)
        let weeks = TodayModel.plannedWeeks(
            starts: [previous, closed], current: closed, garminCurrent: 20,
            cache: [previous.iso: 55, closed.iso: 60], plan: [closed: 68]
        )
        #expect(weeks == [previous: 55, closed: 68])
        #expect(TodayModel.plannedWeeks(starts: [], current: closed, garminCurrent: 20, cache: [closed.iso: 60], plan: [:]) == [closed: 60])
        #expect(TodayModel.plannedWeeks(starts: [], current: closed, garminCurrent: 20, cache: [:], plan: [:]) == [closed: 20])
    }

    @Test func emailOfThePublishedWeekComesBackUntilItIsSent() {
        let now = Date(timeIntervalSince1970: 0)
        let wednesday = next.adding(days: 2)
        let requeued = WeeklyPublishStore.requeued(published: next, pending: nil, sent: nil, today: wednesday, now: now)
        #expect(requeued?.week == next.iso)
        #expect(requeued?.closed == closed.iso)
        #expect(WeeklyPublishStore.requeued(published: next, pending: nil, sent: next, today: wednesday, now: now) == nil)
        #expect(WeeklyPublishStore.requeued(published: next, pending: requeued, sent: nil, today: wednesday, now: now) == nil)
        #expect(WeeklyPublishStore.requeued(published: next, pending: nil, sent: nil, today: next.adding(days: 7), now: now) == nil)
        #expect(WeeklyPublishStore.requeued(published: nil, pending: nil, sent: nil, today: wednesday, now: now) == nil)
    }
}
