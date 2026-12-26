import Foundation

struct AppleTextStore {
    let defaults: UserDefaults

    private typealias C = AppleTextConstants

    private struct Entry: Codable {
        let texts: [String: String]
        let at: Date
    }

    func texts(_ id: String) -> [String: String] {
        all[id]?.texts ?? [:]
    }

    func save(_ texts: [String: String], for id: String, now: Date) {
        var entries = all
        entries[id] = Entry(texts: texts, at: now)
        let kept = entries.sorted { $0.value.at > $1.value.at }.prefix(C.keptTexts)
        defaults.set(try? JSONEncoder().encode(Dictionary(uniqueKeysWithValues: kept.map { ($0.key, $0.value) })), forKey: C.storeKey)
    }

    private var all: [String: Entry] {
        defaults.data(forKey: C.storeKey).flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
    }
}
