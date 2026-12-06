import Foundation
import RemoteSync

struct WatchFaceLayoutStore {
    var defaults: UserDefaults = AccountScope.current.defaults

    private typealias C = WatchFaceConstants

    func layout() -> WatchFaceLayout {
        defaults.data(forKey: C.layoutDefaultsKey).flatMap { try? JSONDecoder().decode(WatchFaceLayout.self, from: $0) } ?? .standard
    }

    func save(_ layout: WatchFaceLayout) {
        defaults.set(try? JSONEncoder().encode(layout), forKey: C.layoutDefaultsKey)
    }
}
