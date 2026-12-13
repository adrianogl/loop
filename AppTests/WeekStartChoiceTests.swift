import Foundation
import GarminAPI
import Insights
import MFIT
import Testing
import TrainingCore
@testable import loop

@MainActor @Suite struct WeekStartModelTests {
    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "week-start-\(UUID())")!
    }

    @Test func choosingSundaySavesPublishesAndRecalculates() async {
        let store = defaults()
        var published: [WeekStart] = []
        var changes = 0
        let model = WeekStartModel(defaults: store, publish: { published.append($0) })
        model.onChange = { changes += 1 }

        await model.choose(.sunday)

        #expect(model.start == .sunday)
        #expect(store.string(forKey: WeekStartConstants.defaultsKey) == "sunday")
        #expect(published == [.monday, .sunday])
        #expect(changes == 1)
        #expect(model.garmin == .notConnected)
    }

    @Test func choosingTheSameDayDoesNothing() async {
        var changes = 0
        let model = WeekStartModel(defaults: defaults(), publish: { _ in })
        model.onChange = { changes += 1 }

        await model.choose(.monday)

        #expect(changes == 0)
        #expect(model.garmin == .unknown)
    }

    @Test func choiceFromAnotherDeviceIsPickedUp() async {
        let store = defaults()
        var published: [WeekStart] = []
        let model = WeekStartModel(defaults: store, publish: { published.append($0) })

        store.set("sunday", forKey: WeekStartConstants.defaultsKey)
        await model.reloadFromDefaults()

        #expect(model.start == .sunday)
        #expect(published.last == .sunday)
    }

    @Test func preferenceSyncsBetweenDevicesAndStaysPerAccount() {
        #expect(DeviceSyncConstants.trackedKeys.contains(WeekStartConstants.defaultsKey))
        #expect(AccountScopeConstants.scopedDefaultsKeys.contains(WeekStartConstants.defaultsKey))
    }
}

private final class GarminSettingsTransport: HTTPTransport, @unchecked Sendable {
    var day: WeekStart
    var appliesWrites: Bool
    private(set) var methods: [String] = []

    init(day: WeekStart, appliesWrites: Bool) {
        self.day = day
        self.appliesWrites = appliesWrites
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        methods.append(request.httpMethod ?? "GET")
        if request.httpMethod == "PUT", appliesWrites { day = day == .monday ? .sunday : .monday }
        let id = day == .sunday ? 2 : 3
        let body = #"{"preferredLocale":"pt_BR","firstDayOfWeek":{"dayId":\#(id),"dayName":"\#(day.rawValue)","sortOrder":\#(id),"isPossibleFirstDay":true}}"#
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }
}

@MainActor @Suite struct WeekStartGarminTests {
    private func model(_ transport: GarminSettingsTransport, start: WeekStart = .monday) throws -> WeekStartModel {
        let store = KeychainGarminSessionStore(keychain: MemoryKeyStore())
        try store.save(GarminAccountSession(accessToken: "t", refreshToken: "r", clientId: "C", expiresAt: .distantFuture))
        let client = GarminAccountClient(transport: transport, store: store)
        let defaults = UserDefaults(suiteName: "week-garmin-\(UUID())")!
        defaults.set(start.rawValue, forKey: WeekStartConstants.defaultsKey)
        let model = WeekStartModel(defaults: defaults, publish: { _ in })
        model.client = { client }
        return model
    }

    @Test func syncWithoutAChoiceOnlyReadsTheAccount() async throws {
        let transport = GarminSettingsTransport(day: .sunday, appliesWrites: true)
        let model = try model(transport)

        await model.checkGarmin()
        await model.checkGarmin()

        #expect(transport.methods == ["GET", "GET"])
        #expect(model.garmin == .differs(.sunday))
        #expect(WeekStartText.action(model.garmin, start: model.start) == "Usar segunda na Garmin")
        #expect(WeekStartText.notice(model.garmin)?.title == "A conta Garmin começa no domingo")
        #expect(model.watchNeedsWeekDoneKm)
    }

    @Test func buttonWritesTheChosenDay() async throws {
        let transport = GarminSettingsTransport(day: .sunday, appliesWrites: true)
        let model = try model(transport)
        await model.checkGarmin()

        await model.resolveGarmin()

        #expect(transport.methods.filter { $0 == "PUT" }.count == 1)
        #expect(transport.day == .monday)
        guard case .matching = model.garmin else { Issue.record("status \(model.garmin)"); return }
        #expect(!model.watchNeedsWeekDoneKm)
    }

    @Test func failedWriteIsNotRepeatedOnSync() async throws {
        let transport = GarminSettingsTransport(day: .monday, appliesWrites: false)
        let model = try model(transport)

        await model.choose(.sunday)
        #expect(transport.methods.filter { $0 == "PUT" }.count == 1)
        #expect(model.garmin == .failed(.monday))
        #expect(WeekStartText.action(model.garmin, start: model.start) == "Tentar de novo")
        #expect(WeekStartText.notice(model.garmin)?.text == WeekStartText.manualPath)

        await model.checkGarmin()
        await model.checkGarmin()
        #expect(transport.methods.filter { $0 == "PUT" }.count == 1)
        #expect(model.garmin == .failed(.monday))

        await model.resolveGarmin()
        #expect(transport.methods.filter { $0 == "PUT" }.count == 2)
    }

    @Test func choosingTheDayTheAccountAlreadyHasDoesNotWrite() async throws {
        let transport = GarminSettingsTransport(day: .sunday, appliesWrites: true)
        let model = try model(transport)

        await model.choose(.sunday)

        #expect(!transport.methods.contains("PUT"))
        guard case .matching = model.garmin else { Issue.record("status \(model.garmin)"); return }
    }

    @Test func watchGetsTheDoneKmOnlyWhileTheAccountIsUnknownOrDifferent() async throws {
        let transport = GarminSettingsTransport(day: .monday, appliesWrites: true)
        let model = try model(transport)
        #expect(model.watchNeedsWeekDoneKm)

        await model.checkGarmin()
        #expect(!model.watchNeedsWeekDoneKm)

        model.client = { nil }
        await model.checkGarmin()
        #expect(model.garmin == .notConnected)
        #expect(model.watchNeedsWeekDoneKm)
    }
}

@Suite struct WeekStartLabelsTests {
    @Test func stripStartsOnTheChosenDay() {
        #expect(WeekStartText.stripLabels(.monday) == ["SEG", "TER", "QUA", "QUI", "SEX", "SÁB", "DOM"])
        #expect(WeekStartText.stripLabels(.sunday) == ["DOM", "SEG", "TER", "QUA", "QUI", "SEX", "SÁB"])
    }

    @Test func weekdayNamesKeepTheirMeaning() {
        let wednesday = Day(iso: "2026-11-18")!
        WeekStart.$scoped.withValue(.sunday) {
            #expect(TrainerText.weekdayShort(wednesday) == "qua")
            #expect(StrengthText.weekdays[wednesday.isoWeekday - 1] == "qua")
        }
    }

    @Test func monthGridAndListsRotate() {
        let november = Day(iso: "2026-11-01")!
        let mondayGrid = WeekStart.$scoped.withValue(.monday) { WorkoutCalendarModel.grid(month: november) }
        let sundayGrid = WeekStart.$scoped.withValue(.sunday) { WorkoutCalendarModel.grid(month: november) }

        #expect(mondayGrid.first == Day(iso: "2026-10-26"))
        #expect(sundayGrid.first == Day(iso: "2026-11-01"))
        #expect(WeekStart.$scoped.withValue(.sunday) { StrengthPlanText.endedBody(done: 3, planned: 4, weekdays: [1, 7]) }.contains("Domingos e segundas"))
    }

    @Test func weeklyReportClosesOnTheLastDay() {
        let saturday = Day(iso: "2026-11-21")!
        let sunday = Day(iso: "2026-11-22")!

        WeekStart.$scoped.withValue(.sunday) {
            #expect(WeeklyReportBuilder.reportWeek(today: saturday)?.isCurrent == true)
            #expect(WeeklyReportBuilder.reportWeek(today: saturday)?.start == Day(iso: "2026-11-15"))
            #expect(WeeklyReportBuilder.reportWeek(today: sunday)?.start == Day(iso: "2026-11-15"))
            #expect(WeeklyReportBuilder.reportWeek(today: sunday)?.isCurrent == false)
        }
        #expect(WeeklyReportBuilder.reportWeek(today: saturday) == nil)
    }
}

@Suite struct WeekStartPublishTests {
    private let closed = Day(iso: "2026-11-22")!
    private let next = Day(iso: "2026-11-29")!
    private var saturday: Day { closed.adding(days: 6) }

    private func decide(_ today: Day, hour: Int, published: Day?, done: Set<Day> = [], postponed: Bool = false) -> WeeklyPublishDecision? {
        let closed = closed
        return WeekStart.$scoped.withValue(.sunday) {
            WeeklyPublishRule.decide(
                today: today, hour: hour, published: published, runDone: { done.contains($0) },
                lastRun: { week in postponed && week == closed ? WeeklyPublishLastRun(day: week.firstDay(onISOWeekday: WeeklyPublishConstants.saturdayISOWeekday).adding(days: 1), isLong: true, postponed: true) : WeeklyPublishRule.lastRun(plan: nil, closed: week) }
            )
        }
    }

    @Test func saturdayIsTheLastDayAndPublishesTheNextWeek() {
        #expect(decide(saturday, hour: 9, published: closed, done: [saturday]) == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .long))
        #expect(decide(saturday, hour: 19, published: closed) == nil)
        #expect(decide(saturday, hour: 20, published: closed) == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time))
    }

    @Test func sundayCatchesUpAMissedPublication() {
        #expect(decide(next, hour: 7, published: closed) == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .time))
        #expect(decide(next, hour: 7, published: next) == nil)
        #expect(decide(next.adding(days: 2), hour: 21, published: next, done: [next.adding(days: 2)]) == nil)
    }

    @Test func postponedLongWaitsForSunday() {
        let sunday = next
        #expect(decide(saturday, hour: 21, published: closed, postponed: true) == nil)
        #expect(decide(sunday, hour: 9, published: closed, postponed: true) == nil)
        #expect(decide(sunday, hour: 9, published: closed, done: [sunday], postponed: true) == WeeklyPublishDecision(closedStart: closed, nextStart: next, trigger: .long))
        #expect(decide(sunday, hour: 20, published: closed, postponed: true)?.trigger == .time)
        #expect(decide(sunday.adding(days: 1), hour: 7, published: closed, postponed: true)?.trigger == .time)
    }

    @Test func switchingBackToMondayDoesNotPublishTheSameWeekAgain() {
        let publishedOnSaturday = next
        for (day, hours) in [(next, [7, 9, 20, 23]), (next.adding(days: 1), [7, 20]), (next.adding(days: 2), [9])] {
            for hour in hours {
                let decision = WeekStart.$scoped.withValue(.monday) {
                    WeeklyPublishRule.decide(today: day, hour: hour, published: publishedOnSaturday, runDone: { _ in true })
                }
                #expect(decision == nil, "\(day.iso) \(hour)h")
            }
        }
        let pending = WeeklyPendingEmail(week: next.iso, closed: closed.iso, trigger: .long, publishedAt: .now)
        WeekStart.$scoped.withValue(.monday) {
            #expect(WeeklyPublishStore.keepsPending(pending, today: next.adding(days: 1)))
            #expect(WeeklyPublishStore.requeued(published: next, pending: nil, sent: next, today: next.adding(days: 1), now: .now) == nil)
            #expect(TrainerSendWindow.weekStart(today: next, published: next) == next.adding(days: 1))
            #expect(TrainerSendWindow.weekStart(today: next.adding(days: 1), published: next) == next.adding(days: 1))
        }
    }

    @Test func mondayModeKeepsItsPublication() {
        let monday = Day(iso: "2026-11-30")!
        WeekStart.$scoped.withValue(.monday) {
            #expect(WeeklyPublishRule.decide(today: monday.adding(days: 5), hour: 20, published: monday, runDone: { _ in false })
                == WeeklyPublishDecision(closedStart: monday, nextStart: monday.adding(days: 7), trigger: .time))
            #expect(WeeklyPublishRule.decide(today: monday.adding(days: 6), hour: 9, published: monday.adding(days: 7), runDone: { _ in false }) == nil)
        }
    }

    @Test func watchWindowAlwaysEndsOnSaturday() {
        #expect(TrainerSendWindow.shownLast(weekStart: next, days: [next]) == next.adding(days: 6))
        #expect(TrainerSendWindow.shownLast(weekStart: next, days: []) == next.adding(days: 6))
        #expect(WeekStart.$scoped.withValue(.sunday) { TrainerSendWindow.lastDay(today: closed.adding(days: 3), published: closed) } == saturday)
        #expect(WeeklyPublishText.noticeBody(count: 6, first: next, last: next.adding(days: 6), closedIndex: nil, doneKm: 40, plannedKm: nil, email: false)
            == "6 treinos de dom a sáb. A semana passada fechou com 40 km.")
        #expect(WeeklyPublishText.weekNote(.sunday).contains("de domingo a sábado"))
    }
}

@Suite struct WeekStartStrengthDatesTests {
    @Test func mfitDaysKeepTheirDatesAfterTheSwitch() {
        let program = MFITProgram(id: 1, title: "Treino", start: "2026-11-01", end: "2026-12-31", workouts: [
            MFITWorkout(id: 10, title: "MMII", order: 0, blocks: [], completions: []),
            MFITWorkout(id: 11, title: "MMSS", order: 1, blocks: [], completions: []),
            MFITWorkout(id: 12, title: "Core", order: 2, blocks: [], completions: []),
        ])
        let schedule = StrengthSchedule(defaults: UserDefaults(suiteName: "week-start-strength-\(UUID())")!)
        let first = Day(iso: "2026-11-22")!
        let last = Day(iso: "2026-12-05")!

        let monday = WeekStart.$scoped.withValue(.monday) { schedule.workouts(program, from: first, through: last).map(\.day) }
        let sunday = WeekStart.$scoped.withValue(.sunday) { schedule.workouts(program, from: first, through: last).map(\.day) }

        #expect(monday == sunday)
        #expect(sunday.compactMap(Day.init(iso:)).map(\.isoWeekday) == [1, 3, 5, 1, 3, 5])
    }

    @Test func trainerSessionsStayOnTheirWeekday() {
        let sessions = [TrainerStrengthSession(weekday: 3, group: .lower, legLoad: .heavy, name: "MMII", source: .trainer)]
        let sunday = Day(iso: "2026-11-22")!

        let tally = StrengthTally.week(start: sunday, sessions: sessions, doneDays: [Day(iso: "2026-11-25")!])

        #expect(tally == [StrengthSourceTally(source: .trainer, done: 1, planned: 1)])
    }
}
