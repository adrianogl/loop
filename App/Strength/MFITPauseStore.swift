import Foundation
import Insights

struct MFITPauseStore {
    let defaults: UserDefaults

    init(defaults: UserDefaults = AccountScope.current.defaults) {
        self.defaults = defaults
    }

    func load() -> MFITPauses {
        defaults.data(forKey: StrengthConstants.mfitPausesDefaultsKey).flatMap { try? JSONDecoder().decode(MFITPauses.self, from: $0) } ?? .none
    }

    func save(_ pauses: MFITPauses) {
        guard let data = try? JSONEncoder().encode(pauses) else { return }
        defaults.set(data, forKey: StrengthConstants.mfitPausesDefaultsKey)
    }
}
