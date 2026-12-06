import Foundation
import Observation

@MainActor @Observable final class AppUpdateModel {
    private typealias C = AppUpdateConstants

    private(set) var update: AppUpdate?
    private(set) var summary: AppVersionSummary
    private(set) var dismissedDay: String?
    private(set) var loopURL: URL?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let installed: String
    @ObservationIgnored private let bundleId: String?
    @ObservationIgnored private let scheduler: any NotificationScheduling
    @ObservationIgnored private let isEnabled: @MainActor () -> Bool
    @ObservationIgnored private let fetch: @Sendable (URL) async throws -> Data
    @ObservationIgnored private let url: URL
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar

    init(
        defaults: UserDefaults = .standard, installed: String = AppBuildInfo().version, bundleId: String? = Bundle.main.bundleIdentifier,
        scheduler: any NotificationScheduling = UserNotificationScheduler(),
        isEnabled: @escaping @MainActor () -> Bool = { NotificationPreferences().isEnabled(.appVersion) },
        fetch: @escaping @Sendable (URL) async throws -> Data = { try await URLSession.shared.data(from: $0).0 },
        url: URL = AppConstants.remoteSyncBaseURL.appending(path: AppUpdateConstants.filePath),
        now: @escaping () -> Date = { .now }, calendar: Calendar = .current
    ) {
        self.defaults = defaults
        self.installed = installed
        self.bundleId = bundleId
        self.scheduler = scheduler
        self.isEnabled = isEnabled
        self.fetch = fetch
        self.url = url
        self.now = now
        self.calendar = calendar
        dismissedDay = defaults.string(forKey: C.dismissedDayDefaultsKey)
        let cached = Self.cachedRelease(defaults)
        let cachedLoop = cached?.loopURL(bundleId: bundleId)
        loopURL = cachedLoop
        update = cached.flatMap { AppVersion.update(for: $0, installed: installed, bundleId: bundleId) }
        summary = AppVersion.summary(release: Self.newest(cached, AppVersion.bundledRelease()), installed: installed, hidesUpdate: cachedLoop != nil)
    }

    var showsNotice: Bool {
        update != nil && dismissedDay != dayKey(now())
    }

    func refresh(force: Bool = false) async {
        let current = now()
        if !force, let last = defaults.object(forKey: C.lastCheckDefaultsKey) as? Date, current.timeIntervalSince(last) < C.checkInterval {
            await syncNotification()
            return
        }
        guard let data = try? await fetch(url), let release = try? JSONDecoder().decode(AppRelease.self, from: data) else { return }
        defaults.set(data, forKey: C.releaseDefaultsKey)
        defaults.set(current, forKey: C.lastCheckDefaultsKey)
        loopURL = release.loopURL(bundleId: bundleId)
        update = AppVersion.update(for: release, installed: installed, bundleId: bundleId)
        summary = AppVersion.summary(release: Self.newest(release, AppVersion.bundledRelease()), installed: installed, hidesUpdate: loopURL != nil)
        await syncNotification()
    }

    func dismiss() {
        let day = dayKey(now())
        dismissedDay = day
        defaults.set(day, forKey: C.dismissedDayDefaultsKey)
    }

    func syncNotification() async {
        guard let update, isEnabled() else {
            await scheduler.cancel(id: C.notificationId)
            return
        }
        await scheduler.scheduleDaily(
            id: C.notificationId, title: AppUpdateText.title(update), text: AppUpdateText.body(update), link: C.deepLink, hour: C.notifyHour
        )
    }

    private static func newest(_ first: AppRelease?, _ second: AppRelease?) -> AppRelease? {
        guard let first, let second else { return first ?? second }
        return AppVersion.isNewer(second.versao, than: first.versao) ? second : first
    }

    private static func cachedRelease(_ defaults: UserDefaults) -> AppRelease? {
        defaults.data(forKey: C.releaseDefaultsKey).flatMap { try? JSONDecoder().decode(AppRelease.self, from: $0) }
    }

    private func dayKey(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
