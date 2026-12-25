import Foundation
import Observation
import UIKit

@MainActor @Observable final class InstallExpiryModel {
    private typealias C = InstallExpiryConstants

    let expiry: Date?
    let source: InstallSource
    let device: String

    @ObservationIgnored private let scheduler: any NotificationScheduling
    @ObservationIgnored private let isEnabled: @MainActor () -> Bool
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored let calendar: Calendar

    init(
        expiry: Date? = ProvisioningProfile.expiration(), source: InstallSource = AppBuildInfo.installSource(),
        device: String = UIDevice.current.model, scheduler: any NotificationScheduling = NoticeInboxScheduler.standard,
        isEnabled: @escaping @MainActor () -> Bool = { NotificationPreferences().isEnabled(.installExpiry) },
        now: @escaping () -> Date = { .now }, calendar: Calendar = .current
    ) {
        self.expiry = expiry
        self.source = source
        self.device = device
        self.scheduler = scheduler
        self.isEnabled = isEnabled
        self.now = now
        self.calendar = calendar
    }

    var daysLeft: Int? {
        guard let expiry else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now()), to: calendar.startOfDay(for: expiry)).day
    }

    var showsNotice: Bool {
        guard let daysLeft, let expiry else { return false }
        return daysLeft <= C.warningDays && expiry > now()
    }

    var notice: InstallExpiryNotice? {
        guard showsNotice, let expiry, let daysLeft else { return nil }
        return InstallExpiryText.notice(expiry: expiry, daysLeft: daysLeft, source: source, calendar: calendar)
    }

    func refresh() async {
        for daysBefore in 0...C.warningDays {
            await scheduler.cancel(id: C.notificationPrefix + String(daysBefore))
        }
        guard let expiry, isEnabled() else { return }
        let current = now()
        for daysBefore in 0...C.warningDays {
            guard let day = calendar.date(byAdding: .day, value: -daysBefore, to: calendar.startOfDay(for: expiry)),
                  let at = calendar.date(bySettingHour: C.notifyHour, minute: 0, second: 0, of: day),
                  at > current, at < expiry else { continue }
            await scheduler.schedule(
                id: C.notificationPrefix + String(daysBefore), title: InstallExpiryText.notificationTitle(expiry: expiry, daysLeft: daysBefore, calendar: calendar),
                text: InstallExpiryText.notification(daysLeft: daysBefore, source: source, device: device), link: C.deepLink, at: at
            )
        }
    }
}
