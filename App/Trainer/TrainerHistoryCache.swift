import Insights
import Storage

@MainActor final class TrainerHistoryCache {
    private var entries: [TrainerHistoryKey: (revision: Int, history: TrainerHistory)] = [:]
    private let revision: () -> Int

    init(revision: @escaping () -> Int = { StoreRevision.current &+ CrossingMapStore.revision }) {
        self.revision = revision
    }

    func history(for key: TrainerHistoryKey, load: () async -> TrainerHistory) async -> TrainerHistory {
        let current = revision()
        if let entry = entries[key], entry.revision == current { return entry.history }
        let loaded = await load()
        entries = entries.filter { $0.key.day == key.day && $0.value.revision == current }
        entries[key] = (current, loaded)
        return loaded
    }
}
