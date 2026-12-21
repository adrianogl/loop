import Foundation
import Insights

enum MoreStatus {
    private typealias T = MoreText

    static func run(plan: TrainerPlan?, weekIndex: Int?, ended: Bool) -> String {
        guard let plan else { return T.noRunPlan }
        let progress = ended ? T.cycleEnded : TrainerText.weekProgress(index: weekIndex, total: plan.weeks.count)
        return [plan.target.name, progress].compactMap { $0 }.joined(separator: T.separator)
    }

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

    static func history(_ summary: TrainerPlanHistorySummary) -> String {
        let parts = [summary.changeCount > 0 ? T.changes(summary.changeCount) : nil, summary.previousCycles > 0 ? T.cycles(summary.previousCycles) : nil].compactMap { $0 }
        return parts.isEmpty ? T.noHistory : parts.joined(separator: T.separator)
    }

    static func watch(kind: WatchKind?, onWatch: String?) -> String {
        let kind = kind ?? .garmin
        guard kind.usesGarmin, let onWatch else { return kind.title }
        return kind.title + T.separator + onWatch
    }

    static func about(version: String, build: String) -> String {
        T.version(SettingsVersionText.installedValue(version: version, build: build)) + T.separator + T.licenses
    }

    static func connection(connected: Bool, lost: Bool, required: Bool) -> MoreConnectionState {
        if lost || (required && !connected) { return .attention }
        return connected ? .connected : .off
    }

    static func badge(_ state: MoreConnectionState) -> MoreBadge {
        switch state {
        case .connected: MoreBadge(tone: .good, text: T.badgeConnected)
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
