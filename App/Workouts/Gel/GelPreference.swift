import Foundation
import Insights

enum GelPreference {
    private typealias C = GelPreferenceConstants

    static func grams(_ defaults: UserDefaults) -> Int {
        (defaults.object(forKey: C.gramsDefaultsKey) as? Int).map(GelPlanner.clamped) ?? C.defaultGrams
    }
}
