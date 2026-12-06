import Foundation
import Observation

@MainActor @Observable final class LoopNoticeModel {
    private typealias C = LoopNoticeConstants

    private(set) var dismissedAt: Date?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let scheduler: any NotificationScheduling
    @ObservationIgnored private let isEnabled: @MainActor () -> Bool
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar

    init(
        defaults: UserDefaults = .standard, scheduler: any NotificationScheduling = NoticeInboxScheduler.standard,
        isEnabled: @escaping @MainActor () -> Bool = { NotificationPreferences().isEnabled(.loopApp) },
        now: @escaping () -> Date = { .now }, calendar: Calendar = .current
    ) {
        self.defaults = defaults
        self.scheduler = scheduler
        self.isEnabled = isEnabled
        self.now = now
        self.calendar = calendar
        dismissedAt = defaults.object(forKey: C.dismissedAtDefaultsKey) as? Date
    }

    var showsCard: Bool {
        guard let dismissedAt, let until = calendar.date(byAdding: .day, value: C.hideDays, to: dismissedAt) else { return true }
        return now() >= until
    }

    func dismiss() {
        let current = now()
        dismissedAt = current
        defaults.set(current, forKey: C.dismissedAtDefaultsKey)
    }

    func syncNotification(available: Bool) async {
        let current = now()
        if available, defaults.object(forKey: C.firstSeenDefaultsKey) == nil {
            defaults.set(current, forKey: C.firstSeenDefaultsKey)
        }
        guard available, isEnabled(), let firstSeen = defaults.object(forKey: C.firstSeenDefaultsKey) as? Date else {
            await scheduler.cancel(id: C.notificationId)
            return
        }
        guard let day = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: firstSeen)),
              let at = calendar.date(bySettingHour: C.notifyHour, minute: 0, second: 0, of: day), at > current else { return }
        await scheduler.schedule(id: C.notificationId, title: LoopNoticeText.title, text: LoopNoticeText.notificationText, link: C.deepLink, at: at)
    }
}
