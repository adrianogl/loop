import CryptoKit
import Foundation
import LoopCore

struct WeeklyPublishStore {
    var defaults: UserDefaults = AccountScope.current.defaults

    private typealias C = WeeklyPublishConstants

    func publishedWeek() -> Day? {
        defaults.string(forKey: C.publishedWeekKey).flatMap(Day.init(iso:))
    }

    func markPublished(_ week: Day) {
        advance(week, key: C.publishedWeekKey)
    }

    var publishMinutes: Int {
        defaults.object(forKey: C.publishMinutesKey) as? Int ?? C.defaultPublishMinutes
    }

    func setPublishMinutes(_ minutes: Int) {
        defaults.set(minutes, forKey: C.publishMinutesKey)
    }

    func pendingEmail() -> WeeklyPendingEmail? {
        defaults.data(forKey: C.pendingEmailKey).flatMap { try? JSONDecoder().decode(WeeklyPendingEmail.self, from: $0) }
    }

    func savePending(_ email: WeeklyPendingEmail) {
        defaults.set(try? JSONEncoder().encode(email), forKey: C.pendingEmailKey)
    }

    func clearPending() {
        defaults.removeObject(forKey: C.pendingEmailKey)
    }

    func pauseEmail(token: String) {
        defaults.set(Self.digest(token), forKey: C.emailPausedTokenKey)
    }

    func isEmailPaused(token: String) -> Bool {
        defaults.string(forKey: C.emailPausedTokenKey) == Self.digest(token)
    }

    func cachePlanned(week: Day, km: Double) {
        var cache = (defaults.dictionary(forKey: AppConstants.plannedWeeksDefaultsKey) as? [String: Double]) ?? [:]
        cache[week.iso] = km
        defaults.set(cache, forKey: AppConstants.plannedWeeksDefaultsKey)
    }

    private static func digest(_ token: String) -> String {
        SHA256.hash(data: Data(token.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    var emailUnverified: Bool {
        defaults.bool(forKey: C.emailUnverifiedKey)
    }

    func setEmailUnverified(_ value: Bool) {
        defaults.set(value, forKey: C.emailUnverifiedKey)
    }

    func emailSentWeek() -> Day? {
        defaults.string(forKey: C.emailSentWeekKey).flatMap(Day.init(iso:))
    }

    func markEmailSent(_ week: Day) {
        advance(week, key: C.emailSentWeekKey)
    }

    private func advance(_ week: Day, key: String) {
        defaults.set(max(week.iso, defaults.string(forKey: key) ?? week.iso), forKey: key)
    }

    static func isEmailSent(for published: Day, sent: Day?) -> Bool {
        sent.map { $0.mainISOWeekStart >= published.mainISOWeekStart } ?? false
    }

    static func requeued(published: Day?, pending: WeeklyPendingEmail?, sent: Day?, today: Day, now: Date) -> WeeklyPendingEmail? {
        guard pending == nil, let published, !isEmailSent(for: published, sent: sent), today.weekStart.mainISOWeekStart <= published.mainISOWeekStart else { return nil }
        return WeeklyPendingEmail(
            week: published.iso, closed: published.adding(days: -C.daysPerWeek).iso, trigger: .time, publishedAt: now
        )
    }

    static func keepsPending(_ email: WeeklyPendingEmail, today: Day) -> Bool {
        guard let week = Day(iso: email.week) else { return false }
        return today.weekStart.mainISOWeekStart <= week.mainISOWeekStart
    }
}

struct WeeklyEmailPreference {
    var defaults: UserDefaults = AccountScope.current.defaults
    var now: () -> Date = { .now }

    private typealias C = WeeklyPublishConstants

    var isEnabled: Bool {
        defaults.object(forKey: C.emailKey) as? Bool ?? true
    }

    var updatedAt: Date? {
        defaults.object(forKey: C.emailStampKey) as? Date
    }

    func set(_ enabled: Bool) {
        defaults.set(enabled, forKey: C.emailKey)
        defaults.set(now(), forKey: C.emailStampKey)
    }
}
