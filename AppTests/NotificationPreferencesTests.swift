import Foundation
import Insights
import Testing
import TrainingCore
@testable import trAIning

@MainActor @Suite struct NotificationPreferencesTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }

    private func date(hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: hour))!
    }

    private func off(_ kinds: NoticeKind...) -> (UserDefaults, NotificationPreferences) {
        let defaults = UserDefaults(suiteName: "notice-prefs-\(UUID())")!
        let preferences = NotificationPreferences(defaults: defaults)
        kinds.forEach { preferences.set($0, false) }
        return (defaults, preferences)
    }

    @Test func everyNoticeStartsOnAndBelongsToOneGroup() {
        let preferences = NotificationPreferences(defaults: UserDefaults(suiteName: "notice-prefs-\(UUID())")!)
        #expect(NoticeKind.allCases.allSatisfy(preferences.isEnabled))
        #expect(preferences.planChangeEmail)
        let grouped = NoticeGroup.allCases.flatMap(NotificationPreferences.kinds)
        #expect(grouped.count == NoticeKind.allCases.count)
        #expect(Set(grouped) == Set(NoticeKind.allCases))
        #expect(NoticeKind.allCases.allSatisfy { !(NotificationPreferencesConstants.idPrefixes[$0] ?? []).isEmpty })
    }

    @Test func keepsTheTwoExistingTogglesOnTheirKeys() {
        let defaults = UserDefaults(suiteName: "notice-prefs-\(UUID())")!
        defaults.set(false, forKey: "morningNoticeEnabled")
        defaults.set(false, forKey: "workoutNoticeEnabled")
        let preferences = NotificationPreferences(defaults: defaults)
        #expect(!preferences.isEnabled(.morning))
        #expect(!preferences.isEnabled(.workoutFinish))
        #expect(!MorningNoticeSettings(defaults: defaults).enabled)
        preferences.set(.longHeat, false)
        #expect(defaults.object(forKey: "notice.longHeat") as? Bool == false)
        #expect(!NotificationPreferencesConstants.syncedKeys.contains("morningNoticeEnabled"))
        #expect(NotificationPreferencesConstants.syncedKeys.contains("planChangeEmail"))
        #expect(DeviceSyncConstants.trackedKeys.contains("notice.races"))
    }

    @Test func matchesNotificationIdsToTheirToggle() {
        #expect(NotificationPreferences.owns(.longHeat, id: "long-heat-2026-11-21"))
        #expect(NotificationPreferences.owns(.races, id: "race-eve-ABC"))
        #expect(NotificationPreferences.owns(.strengthRecord, id: "strength-record-supino|2026-11-20"))
        #expect(!NotificationPreferences.owns(.planChanges, id: "trainer-signal-1-2"))
    }

    @Test func heatNoticeOffCancelsAndSkips() async throws {
        let scheduler = FakeNotificationScheduler()
        let (_, preferences) = off(.longHeat)
        let now = date(hour: 10)
        let weather = (5...21).map { HourlyWeather(hour: $0, temperature: $0 <= 6 ? 17 : 27, dewPoint: $0 <= 6 ? 12 : 22) }
        let heat = try #require(TrainerHeatDayBuilder.make(weather: weather, longPace: 330, usualHour: 8))
        await LongHeatNotifier(scheduler: scheduler, preferences: preferences, calendar: calendar, now: { now })
            .update(longDay: Day(iso: "2026-11-21")!, heat: heat)
        #expect(await scheduler.scheduled.isEmpty)
    }

    @Test func watchPendingOffSkips() async {
        let scheduler = FakeNotificationScheduler()
        let (defaults, preferences) = off(.watchPending)
        let tomorrow = Day(iso: "2026-11-21")!
        let now = date(hour: 10)
        let item = TrainerSendItem(key: "run|2026-11-21|Limiar", day: tomorrow, kind: .run, title: "Limiar", payload: Data("v1".utf8))
        let inbox = NoticeInboxStore(defaults: defaults, calendar: calendar, now: { now })
        await WatchPendingNotifier(scheduler: scheduler, inbox: inbox, preferences: preferences, calendar: calendar, now: { now })
            .update(tomorrow: tomorrow, items: [item], records: [:], enabled: true)
        #expect(await scheduler.scheduled.isEmpty)
    }

    @Test func connectionAndClaudeOffSkip() async {
        let scheduler = FakeNotificationScheduler()
        let (defaults, _) = off(.connection, .claudeWorkouts)
        let now = date(hour: 10)
        await ConnectionNotifier(scheduler: scheduler, defaults: defaults, calendar: calendar, now: { now }).lost(.garmin)
        ClaudeMailbox(defaults: defaults).receive(ClaudeInbox(json: "{}", savedAt: Date(timeIntervalSince1970: 1)))
        await ClaudeInboxNotifier(scheduler: scheduler, defaults: defaults, calendar: calendar, now: { now }).check()
        #expect(await scheduler.delivered.isEmpty)
    }

    @Test func missingNightOffCancels() async {
        let scheduler = FakeNotificationScheduler()
        let (defaults, _) = off(.missingNight)
        await MissingNightNotifier(scheduler: scheduler, defaults: defaults, calendar: calendar).update(hasNightData: false, now: date(hour: 5))
        #expect(await scheduler.scheduled.isEmpty)
    }

    @Test func planChangesOffCancelsPendingAndSkips() async {
        let scheduler = FakeNotificationScheduler()
        let (defaults, preferences) = off(.morning)
        let today = Day(iso: "2026-11-20")!
        let tomorrow = today.adding(days: 1)
        let easy = TrainerWorkout(day: tomorrow, kind: .easy, title: "Rodagem 8 km", totalMeters: 8_000, steps: [], rationale: "")
        let long = TrainerWorkout(day: tomorrow, kind: .long, title: "Longão 16 km", totalMeters: 16_000, steps: [], rationale: "")
        let now = date(hour: 23)
        let notifier = TrainerChangeNotifier(scheduler: scheduler, defaults: defaults, calendar: calendar, now: { now })
        await notifier.notify(before: [easy], after: [long], today: today, done: [], watch: { _ in .none })
        #expect(await !scheduler.pending().isEmpty)
        preferences.set(.planChanges, false)
        await notifier.refresh([long], today: today, watch: { _ in .none })
        #expect(await scheduler.pending().isEmpty)
        await notifier.notify(before: [long], after: [easy], today: today, done: [], watch: { _ in .none })
        #expect(await scheduler.scheduled.isEmpty)
    }

    @Test func versionAndExpiryOffSkip() async {
        let scheduler = FakeNotificationScheduler()
        let defaults = UserDefaults(suiteName: "notice-prefs-\(UUID())")!
        let release = AppRelease(versao: "1.11.0", build: 16, versao_app: "1.11.0", notas: [])
        let data = try! JSONEncoder().encode(release)
        let update = AppUpdateModel(
            defaults: defaults, installed: "1.9.0", scheduler: scheduler, isEnabled: { false }, fetch: { _ in data },
            url: URL(string: "https://x.dev/versao.json")!, now: { Date(timeIntervalSince1970: 1_800_000_000) }
        )
        await update.refresh()
        #expect(update.update != nil)
        #expect(await scheduler.daily.isEmpty)
        let expiry = InstallExpiryModel(
            expiry: Date(timeIntervalSince1970: 1_800_000_000), scheduler: scheduler, isEnabled: { false },
            now: { Date(timeIntervalSince1970: 1_799_700_000) }, calendar: calendar
        )
        await expiry.refresh()
        #expect(await scheduler.scheduled.isEmpty)
        let installDefaults = UserDefaults(suiteName: "notice-prefs-\(UUID())")!
        installDefaults.set("1.25.0", forKey: InstallNoticeConstants.versionDefaultsKey)
        let install = InstallNoticeModel(
            defaults: installDefaults, version: "1.26.0", expiry: nil, bundled: nil, scheduler: scheduler, isEnabled: { $0 != .appVersion },
            isActive: { false }, settle: {}
        )
        #expect(await install.check() != nil)
        #expect(await scheduler.delivered.isEmpty)
    }
}
