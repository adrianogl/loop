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

    var eveMinutes: Int {
        defaults.object(forKey: C.eveMinutesKey) as? Int ?? C.defaultEveMinutes
    }

    func setEveMinutes(_ minutes: Int) {
        defaults.set(minutes, forKey: C.eveMinutesKey)
    }

    var nightSilence: NightSilence {
        let standard = C.defaultSilence
        return NightSilence(
            enabled: defaults.object(forKey: C.silenceEnabledKey) as? Bool ?? standard.enabled,
            start: defaults.object(forKey: C.silenceStartKey) as? Int ?? standard.start,
            end: defaults.object(forKey: C.silenceEndKey) as? Int ?? standard.end
        )
    }

    func setNightSilence(_ silence: NightSilence) {
        defaults.set(silence.enabled, forKey: C.silenceEnabledKey)
        defaults.set(silence.start, forKey: C.silenceStartKey)
        defaults.set(silence.end, forKey: C.silenceEndKey)
    }

    func eveDate(on day: Date, calendar: Calendar) -> Date? {
        let minutes = eveMinutes
        return calendar.date(bySettingHour: minutes / C.minutesPerHour, minute: minutes % C.minutesPerHour, second: 0, of: day)
    }

    func delivery(id: String, at date: Date?, now: Date, calendar: Calendar) -> Date? {
        let silence = nightSilence
        guard silence.enabled, !C.silenceExempt.contains(where: { Self.owns($0, id: id) }) else { return date }
        return silence.end(containing: date ?? now, calendar: calendar) ?? date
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
