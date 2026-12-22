import Foundation
import Insights

enum MoreStatus {
    private typealias T = MoreText

    static func strength(plan: StrengthPlan?, ended: Bool, sessions: [TrainerStrengthSession]) -> String {
        let weekly = Set(sessions.map(\.weekday)).count
        guard let plan else { return weekly > 0 ? T.strengthPerWeek(weekly) : T.noStrengthPlan }
        let summary = TrainerPlanSummary.strength(plan: plan, ended: ended, sessions: sessions)
        return [summary.title, summary.validity].compactMap { $0 }.joined(separator: T.separator)
    }

    static func courses(_ library: CourseLibrary) -> String {
        guard !library.courses.isEmpty else { return T.noCourses }
        let bindings = library.typeBindings.count + library.dayBindings.count
        return [T.courses(library.courses.count), bindings > 0 ? T.bindings(bindings) : nil].compactMap { $0 }.joined(separator: T.separator)
    }

    static func watch(kind: WatchKind?, sentWeek: String?) -> String {
        let kind = kind ?? .garmin
        guard kind.usesGarmin, let sentWeek else { return kind.title }
        return String(format: T.weekSentFormat, sentWeek)
    }

    static func lowercasedFirst(_ text: String) -> String {
        text.prefix(1).lowercased() + text.dropFirst()
    }

    static func syncedAt(_ date: Date?, now: Date = .now) -> String {
        guard let date else { return T.badgeConnected }
        let locale = WorkoutConstants.locale
        let time = date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(locale))
        guard !Calendar.current.isDate(date, inSameDayAs: now) else { return String(format: T.syncedTodayFormat, time) }
        return String(format: T.syncedDayFormat, date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).locale(locale)), time)
    }

    static func connection(connected: Bool, lost: Bool, required: Bool) -> MoreConnectionState {
        if lost || (required && !connected) { return .attention }
        return connected ? .connected : .off
    }

    static func badge(_ state: MoreConnectionState) -> MoreBadge {
        switch state {
        case .connected: MoreBadge(tone: .good, text: T.badgeConnected)
        case .paused: MoreBadge(tone: .neutral, text: T.badgePaused)
        case .attention: MoreBadge(tone: .attention, text: T.badgeReconnect)
        case .off: MoreBadge(tone: .neutral, text: T.badgeDisconnected)
        }
    }

    static func claudeBadge(hasToken: Bool) -> MoreBadge {
        hasToken ? MoreBadge(tone: .good, text: T.badgeTokenActive) : MoreBadge(tone: .neutral, text: T.badgeTokenMissing)
    }

    static func account(syncTitle: String?, devices: Int, admin: Bool) -> String? {
        let parts = [syncTitle, devices > 0 ? T.devices(devices) : nil, admin ? T.admin : nil].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: T.separator)
    }

    static func initials(_ name: String?) -> String {
        let words = (name ?? "").split(whereSeparator: \.isWhitespace)
        let letters = [words.first, words.count > 1 ? words.last : nil].compactMap { $0?.first }
        return letters.isEmpty ? MoreConstants.initialsFallback : String(letters).uppercased()
    }

    static func needsAttention(_ states: [MoreConnectionState]) -> Bool {
        states.contains(.attention)
    }
}
