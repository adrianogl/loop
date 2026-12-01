import Foundation

struct NotificationPreferences: @unchecked Sendable {
    var defaults: UserDefaults = AccountScope.current.defaults

    private typealias C = NotificationPreferencesConstants

    func isEnabled(_ kind: NoticeKind) -> Bool {
        defaults.object(forKey: Self.key(kind)) as? Bool ?? Self.defaultValue(kind)
    }

    func set(_ kind: NoticeKind, _ enabled: Bool) {
        defaults.set(enabled, forKey: Self.key(kind))
    }

    var planChangeEmail: Bool {
        defaults.object(forKey: C.planChangeEmailKey) as? Bool ?? C.defaultEnabled
    }

    func setPlanChangeEmail(_ enabled: Bool) {
        defaults.set(enabled, forKey: C.planChangeEmailKey)
    }

    static func key(_ kind: NoticeKind) -> String {
        switch kind {
        case .morning: BackgroundConstants.noticeEnabledDefaultsKey
        case .workoutFinish: WorkoutNoticeConstants.enabledKey
        default: C.keyPrefix + kind.rawValue
        }
    }

    static func kinds(in group: NoticeGroup) -> [NoticeKind] {
        C.groups[group] ?? []
    }

    static func owns(_ kind: NoticeKind, id: String) -> Bool {
        (C.idPrefixes[kind] ?? []).contains { id.hasPrefix($0) }
    }

    private static func defaultValue(_ kind: NoticeKind) -> Bool {
        switch kind {
        case .morning: BackgroundConstants.defaultNoticeEnabled
        case .workoutFinish: WorkoutNoticeConstants.defaultEnabled
        default: C.defaultEnabled
        }
    }
}
