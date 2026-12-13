import Foundation
import Insights
import RemoteSync
import Storage
import SwiftData
import Testing
import TrainingCore
@testable import loop

@Suite struct PublishLongDayTests {
    private let monday = Day(iso: "2026-11-23")!

    private func decide(
        _ today: Day, hour: Int, minute: Int = 0, published: Day?, done: Set<Day> = [], long: Int,
        start: WeekStart = .monday, publishMinutes: Int = WeeklyPublishConstants.defaultPublishMinutes
    ) -> WeeklyPublishDecision? {
        WeekStart.$scoped.withValue(start) {
            WeeklyPublishRule.decide(
                today: today, hour: hour, minute: minute, published: published, runDone: { done.contains($0) },
                lastRun: { WeeklyPublishLastRun(day: $0.firstDay(onISOWeekday: long), isLong: true, postponed: false) }, publishMinutes: publishMinutes
            )
        }
    }

    private func decide(_ today: Day, hour: Int, published: Day?, done: Set<Day> = [], plan: TrainerPlan) -> WeeklyPublishDecision? {
        WeekStart.$scoped.withValue(.monday) {
            WeeklyPublishRule.decide(
                today: today, hour: hour, published: published, runDone: { done.contains($0) },
                lastRun: { WeeklyPublishRule.lastRun(plan: plan, closed: $0) }
            )
        }
    }

    private func plan(longs: [Int], longDay: Int, postponed: [Day] = [], sunday: TrainerDayKind = .off, days: Range<Int> = 0..<14) -> TrainerPlan {
        var plan = TrainerPlan(
            target: TrainerTarget(kind: .text, name: "Aberto"), structure: TrainerEngine.defaultStructure,
            paces: TrainerPaces(easy: 300, long: 300, threshold: 250, vo2max: 230), weeks: [],
            workouts: days.map { offset in
                let kind: TrainerDayKind = longs.contains(offset) ? .long : offset % 7 == 6 ? sunday : .easy
                return TrainerWorkout(day: monday.adding(days: offset), kind: kind, title: kind.rawValue, totalMeters: 8_000, steps: [], rationale: "")
            },
            versions: []
        )
        plan.dayPreference.longDay = longDay
        plan.postponedLongs = postponed
        return plan
    }

    @Test func sundayLongPublishesOnSundayNotSaturday() {
        let saturday = monday.adding(days: 5)
        let sunday = monday.adding(days: 6)
        let next = monday.adding(days: 7)
        #expect(decide(saturday, hour: 21, published: monday, done: [saturday], long: 7) == nil)
        #expect(decide(sunday, hour: 19, published: monday, long: 7) == nil)
        #expect(decide(sunday, hour: 9, published: monday, done: [sunday], long: 7) == WeeklyPublishDecision(closedStart: monday, nextStart: next, trigger: .long))
        #expect(decide(sunday, hour: 20, published: monday, long: 7)?.trigger == .time)
        #expect(decide(next, hour: 7, published: monday, long: 7) == WeeklyPublishDecision(closedStart: monday, nextStart: next, trigger: .time))
    }

    @Test func fridayLongPublishesFromFridayAndCatchesUpOverTheWeekend() {
        let friday = monday.adding(days: 4)
        let next = monday.adding(days: 7)
        #expect(decide(monday.adding(days: 3), hour: 21, published: monday, long: 5) == nil)
        #expect(decide(friday, hour: 8, published: monday, done: [friday], long: 5) == WeeklyPublishDecision(closedStart: monday, nextStart: next, trigger: .long))
        #expect(decide(friday, hour: 19, published: monday, long: 5) == nil)
        #expect(decide(friday, hour: 20, published: monday, long: 5)?.trigger == .time)
        #expect(decide(friday.adding(days: 1), hour: 7, published: monday, long: 5)?.trigger == .time)
        #expect(decide(friday.adding(days: 2), hour: 7, published: monday, long: 5)?.trigger == .time)
    }

    @Test func publishTimeFollowsTheSetting() {
        let saturday = monday.adding(days: 5)
        let halfPastSeven = 19 * 60 + 30
        #expect(decide(saturday, hour: 19, minute: 29, published: monday, long: 6, publishMinutes: halfPastSeven) == nil)
        #expect(decide(saturday, hour: 19, minute: 30, published: monday, long: 6, publishMinutes: halfPastSeven)?.trigger == .time)
        #expect(decide(saturday, hour: 20, published: monday, long: 6, publishMinutes: 21 * 60) == nil)
    }

    @Test func sundayWeekWithSundayLongPublishesOnTheLastDayByTime() {
        let sundayStart = Day(iso: "2026-11-22")!
        let saturday = sundayStart.adding(days: 6)
        let next = sundayStart.adding(days: 7)
        #expect(decide(sundayStart, hour: 21, published: sundayStart, done: [sundayStart], long: 7, start: .sunday) == nil)
        #expect(decide(saturday, hour: 9, published: sundayStart, done: [saturday], long: 7, start: .sunday) == nil)
        #expect(decide(saturday, hour: 20, published: sundayStart, long: 7, start: .sunday)
            == WeeklyPublishDecision(closedStart: sundayStart, nextStart: next, trigger: .time))
    }

    @Test func sundayWeekWithFridayLongPublishesOnFriday() {
        let sundayStart = Day(iso: "2026-11-22")!
        let friday = sundayStart.adding(days: 5)
        #expect(decide(friday, hour: 10, published: sundayStart, done: [friday], long: 5, start: .sunday)
            == WeeklyPublishDecision(closedStart: sundayStart, nextStart: sundayStart.adding(days: 7), trigger: .long))
    }

    @Test func midweekLongPublishesOnTheLastDayByTime() {
        let wednesday = monday.adding(days: 2)
        let sunday = monday.adding(days: 6)
        let next = monday.adding(days: 7)
        for long in [3, 4] {
            let longDay = monday.adding(days: long - 1)
            #expect(decide(longDay, hour: 21, published: monday, done: [longDay], long: long) == nil)
            #expect(decide(monday.adding(days: 5), hour: 21, published: monday, done: [longDay], long: long) == nil)
            #expect(decide(sunday, hour: 19, published: monday, done: [longDay], long: long) == nil)
            #expect(decide(sunday, hour: 20, published: monday, long: long) == WeeklyPublishDecision(closedStart: monday, nextStart: next, trigger: .time))
            #expect(decide(next, hour: 7, published: monday, long: long) == WeeklyPublishDecision(closedStart: monday, nextStart: next, trigger: .time))
        }
        #expect(decide(wednesday, hour: 21, published: monday, done: [wednesday], long: 1) == nil)
    }

    @Test func dayChangedForNextWeekKeepsThisWeeksLong() {
        let thursday = monday.adding(days: 3)
        let saturday = monday.adding(days: 5)
        let next = monday.adding(days: 7)
        let changed = plan(longs: [5, 9], longDay: 3)
        #expect(decide(thursday, hour: 21, published: monday, plan: changed) == nil)
        #expect(decide(saturday, hour: 9, published: monday, done: [saturday], plan: changed)
            == WeeklyPublishDecision(closedStart: monday, nextStart: next, trigger: .long))
    }

    @Test func saturdayToFridayOnSaturdayMorningWaitsForTheLong() {
        let saturday = monday.adding(days: 5)
        let next = monday.adding(days: 7)
        let changed = plan(longs: [5, 11], longDay: 5)
        #expect(decide(saturday, hour: 8, published: monday, plan: changed) == nil)
        #expect(decide(saturday, hour: 10, published: monday, done: [saturday], plan: changed)
            == WeeklyPublishDecision(closedStart: monday, nextStart: next, trigger: .long))
        #expect(decide(saturday, hour: 20, published: monday, plan: changed)?.trigger == .time)
    }

    @Test func postponedWeekAnchorsOnTheNewDay() {
        let saturday = monday.adding(days: 5)
        let sunday = monday.adding(days: 6)
        let postponed = plan(longs: [6, 12], longDay: 6, postponed: [saturday])
        #expect(WeeklyPublishRule.lastRun(plan: postponed, closed: monday) == WeeklyPublishLastRun(day: sunday, isLong: true, postponed: true))
        #expect(decide(saturday, hour: 9, published: monday, done: [saturday], plan: postponed) == nil)
        #expect(decide(saturday, hour: 21, published: monday, plan: postponed) == nil)
        #expect(decide(sunday, hour: 9, published: monday, done: [sunday], plan: postponed)
            == WeeklyPublishDecision(closedStart: monday, nextStart: monday.adding(days: 7), trigger: .long))
    }

    @Test func runAfterTheLongMovesThePublicationToThatDay() {
        let saturday = monday.adding(days: 5)
        let sunday = monday.adding(days: 6)
        let next = monday.adding(days: 7)
        for kind in [TrainerDayKind.easy, .optionalEasy] {
            let withSunday = plan(longs: [5, 12], longDay: 6, sunday: kind)
            #expect(WeeklyPublishRule.lastRun(plan: withSunday, closed: monday) == WeeklyPublishLastRun(day: sunday, isLong: false, postponed: false))
            #expect(decide(saturday, hour: 9, published: monday, done: [saturday], plan: withSunday) == nil)
            #expect(decide(saturday, hour: 21, published: monday, done: [saturday], plan: withSunday) == nil)
            #expect(decide(sunday, hour: 9, published: monday, done: [saturday], plan: withSunday) == nil)
            #expect(decide(sunday, hour: 9, published: monday, done: [sunday], plan: withSunday)
                == WeeklyPublishDecision(closedStart: monday, nextStart: next, trigger: .run))
            #expect(decide(sunday, hour: 20, published: monday, plan: withSunday)?.trigger == .time)
            #expect(decide(next, hour: 7, published: monday, plan: withSunday)?.trigger == .time)
        }
    }

    @Test func lastRunFallsBackToThePreferenceThenSaturday() {
        let withoutRuns = plan(longs: [], longDay: 5, days: 7..<14)
        #expect(WeeklyPublishRule.lastRun(plan: withoutRuns, closed: monday) == WeeklyPublishLastRun(day: monday.adding(days: 4), isLong: true, postponed: false))
        #expect(WeeklyPublishRule.lastRun(plan: nil, closed: monday) == WeeklyPublishLastRun(day: monday.adding(days: 5), isLong: true, postponed: false))
    }

    @Test func nextPublishTextUsesTheRealDay() {
        let sunday = WeeklyPublishRule.anchor(closed: monday, lastRun: WeeklyPublishLastRun(day: monday.adding(days: 6), isLong: true, postponed: false))
        let postponed = WeeklyPublishRule.anchor(closed: monday, lastRun: WeeklyPublishLastRun(day: monday.adding(days: 5), isLong: true, postponed: true))
        let midweek = WeeklyPublishRule.anchor(closed: monday, lastRun: WeeklyPublishLastRun(day: monday.adding(days: 2), isLong: true, postponed: false))
        let sundayStart = Day(iso: "2026-11-22")!
        let firstDay = WeekStart.$scoped.withValue(.sunday) { WeeklyPublishRule.anchor(closed: sundayStart, lastRun: WeeklyPublishLastRun(day: sundayStart, isLong: true, postponed: false)) }
        #expect(WeeklyPublishText.nextPublish(sunday, minutes: 20 * 60) == "após o longão de dom\nou às 20h")
        #expect(WeeklyPublishText.nextPublish(postponed, minutes: 19 * 60 + 30) == "após o longão de sábado\nou às 19h30 de sábado")
        #expect(WeeklyPublishText.nextPublish(midweek, minutes: 20 * 60) == "domingo às 20h")
        let sundayRun = WeeklyPublishRule.anchor(closed: monday, lastRun: WeeklyPublishLastRun(day: monday.adding(days: 6), isLong: false, postponed: false))
        #expect(WeeklyPublishText.nextPublish(sundayRun, minutes: 20 * 60) == "após o treino de dom\nou às 20h")
        #expect(WeeklyPublishText.nextPublish(firstDay, minutes: 20 * 60) == "sábado às 20h")
        #expect(MoreNoticeText.weeklyEmailDetail(weekday: 7) == "No domingo: a semana fechada e a próxima.")
        #expect(MoreNoticeText.weeklyEmailDetail(weekday: 5) == "Na sexta: a semana fechada e a próxima.")
    }
}

@Suite struct NightSilenceTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }

    private func date(day: Int = 20, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private func preferences(_ silence: NightSilence? = nil) -> NotificationPreferences {
        let preferences = NotificationPreferences(defaults: UserDefaults(suiteName: "night-silence-\(UUID())")!)
        if let silence { preferences.setNightSilence(silence) }
        return preferences
    }

    @Test func defaultSilenceGoesFromTenToSix() {
        #expect(preferences().nightSilence == NightSilence(enabled: true, start: 22 * 60, end: 6 * 60))
    }

    @Test func scheduledNoticeInsideTheSilenceWaitsForTheEnd() {
        let preferences = preferences()
        #expect(preferences.delivery(id: "trainer-change-2026-11-21", at: date(hour: 23), now: date(hour: 10), calendar: calendar) == date(day: 21, hour: 6))
        #expect(preferences.delivery(id: "trainer-change-2026-11-21", at: date(hour: 5, minute: 59), now: date(hour: 1), calendar: calendar) == date(hour: 6))
        #expect(preferences.delivery(id: "trainer-change-2026-11-21", at: date(hour: 20), now: date(hour: 10), calendar: calendar) == date(hour: 20))
        #expect(preferences.delivery(id: "trainer-change-2026-11-21", at: date(hour: 6), now: date(hour: 1), calendar: calendar) == date(hour: 6))
    }

    @Test func immediateNoticeInsideTheSilenceIsScheduledForTheEnd() {
        let preferences = preferences()
        #expect(preferences.delivery(id: "trainer-change-2026-11-21", at: nil, now: date(hour: 22, minute: 30), calendar: calendar) == date(day: 21, hour: 6))
        #expect(preferences.delivery(id: "trainer-change-2026-11-21", at: nil, now: date(hour: 12), calendar: calendar) == nil)
    }

    @Test func workoutFinishAndLiveStrengthDoNotWait() {
        let preferences = preferences()
        let night = date(hour: 23)
        #expect(preferences.delivery(id: WorkoutNoticeConstants.idPrefix + "123", at: nil, now: night, calendar: calendar) == nil)
        #expect(preferences.delivery(id: WatchLinkConstants.startedNotificationId, at: nil, now: night, calendar: calendar) == nil)
        #expect(preferences.delivery(id: WatchLinkConstants.startedNotificationId, at: night, now: night, calendar: calendar) == night)
    }

    @Test func raceAndEveNoticesDoNotWait() {
        let preferences = preferences(NightSilence(enabled: true, start: 19 * 60, end: 6 * 60))
        let eve = date(hour: 20)
        for id in [
            RaceNoticeConstants.eveIdPrefix + "2026-11-21", RaceNoticeConstants.morningIdPrefix + "2026-11-21",
            LongHeatNotifierConstants.idPrefix + "2026-11-21", WatchPendingNotifierConstants.idPrefix + "2026-11-21",
        ] {
            #expect(preferences.delivery(id: id, at: eve, now: date(hour: 10), calendar: calendar) == eve)
        }
        #expect(preferences.delivery(id: "trainer-change-2026-11-21", at: eve, now: date(hour: 10), calendar: calendar) == date(day: 21, hour: 6))
    }

    @Test func turnedOffOrSameDayWindowFollowsTheSetting() {
        let off = preferences(NightSilence(enabled: false, start: 22 * 60, end: 6 * 60))
        #expect(off.delivery(id: "trainer-change-x", at: nil, now: date(hour: 23), calendar: calendar) == nil)
        let afternoon = preferences(NightSilence(enabled: true, start: 13 * 60, end: 14 * 60 + 30))
        #expect(afternoon.delivery(id: "trainer-change-x", at: date(hour: 13, minute: 10), now: date(hour: 9), calendar: calendar) == date(hour: 14, minute: 30))
        #expect(afternoon.delivery(id: "trainer-change-x", at: date(hour: 23), now: date(hour: 9), calendar: calendar) == date(hour: 23))
    }
}

@MainActor @Suite struct EveNoticeTimeTests {
    private let tomorrow = Day(iso: "2026-11-21")!

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }

    private func date(hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: hour, minute: minute))!
    }

    private func preferences(eve: Int?) -> NotificationPreferences {
        let preferences = NotificationPreferences(defaults: UserDefaults(suiteName: "eve-\(UUID())")!)
        if let eve { preferences.setEveMinutes(eve) }
        return preferences
    }

    @Test func longHeatFollowsTheEveTime() {
        let now = date(hour: 10)
        let standard = LongHeatNotifier(preferences: preferences(eve: nil), calendar: calendar, now: { now })
        let early = LongHeatNotifier(preferences: preferences(eve: 18 * 60 + 30), calendar: calendar, now: { now })
        #expect(standard.deliveryDate == date(hour: 20))
        #expect(early.deliveryDate == date(hour: 18, minute: 30))
        let late = date(hour: 19)
        #expect(LongHeatNotifier(preferences: preferences(eve: 18 * 60 + 30), calendar: calendar, now: { late }).deliveryDate == nil)
    }

    @Test func watchPendingFollowsTheEveTime() async {
        let scheduler = FakeNotificationScheduler()
        let now = date(hour: 10)
        let inbox = NoticeInboxStore(defaults: UserDefaults(suiteName: "eve-inbox-\(UUID())")!, calendar: calendar, now: { now })
        let item = TrainerSendItem(key: "run|\(tomorrow.iso)|Longão", day: tomorrow, kind: .run, title: "Longão 18 km", payload: Data("v1".utf8))
        let notifier = WatchPendingNotifier(scheduler: scheduler, inbox: inbox, preferences: preferences(eve: 21 * 60), calendar: calendar, now: { now })
        await notifier.update(tomorrow: tomorrow, items: [item], records: [:], enabled: true)
        #expect(await scheduler.scheduled["watch-pending-2026-11-21"]?.at == date(hour: 21))
    }
}

@Suite struct WatchFaceLayoutChoiceTests {
    @Test func layoutIsSavedAndStandardByDefault() {
        let store = WatchFaceLayoutStore(defaults: UserDefaults(suiteName: "face-layout-\(UUID())")!)
        #expect(store.layout() == .standard)
        let chosen = WatchFaceLayout(middle: .race, footer: .agenda, nextWeek: true, seconds: false, weather: true)
        store.save(chosen)
        #expect(store.layout() == chosen)
    }

    @Test func faceCarriesTheChosenLayoutOnly() throws {
        let context = ModelContext(try TrainingSchema.container(inMemory: true))
        let today = Day(iso: "2026-11-20")!
        let chosen = WatchFaceLayout(middle: .workout, footer: .race, nextWeek: false, seconds: true, weather: false)
        #expect(WatchFaceBuilder.face(context: context, summary: .empty, today: today, planned: [], weeklyGoalKm: 0, layout: chosen) == nil)
        #expect(WatchFaceBuilder.face(context: context, summary: .empty, today: today, planned: [], weeklyGoalKm: 40, layout: chosen)?.layout == chosen)
        #expect(WatchFaceBuilder.face(context: context, summary: .empty, today: today, planned: [], weeklyGoalKm: 40)?.layout == nil)
    }
}
