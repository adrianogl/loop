import Foundation
import LoopCore

struct DetailedNarrativePreference {
    var defaults: UserDefaults = AccountScope.current.defaults

    private typealias C = DetailedNarrativeConstants

    var isEnabled: Bool {
        defaults.bool(forKey: C.enabledKey)
    }

    var firstDay: Day? {
        defaults.string(forKey: C.firstDayKey).flatMap(Day.init(iso:))
    }

    func set(_ enabled: Bool) {
        defaults.set(enabled, forKey: C.enabledKey)
    }

    func startWeek(today: Day) {
        guard isEnabled, firstDay == nil else { return }
        defaults.set(today.weekStart.iso, forKey: C.firstDayKey)
    }
}
