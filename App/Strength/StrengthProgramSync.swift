import Foundation
import MFIT
import TrainingCore

@MainActor enum StrengthProgramSync {
    static var changed: (@MainActor (MFITProgramUpdate) async -> Void)?
    private static var cache = AsyncCache<String, MFITProgramUpdate>()

    static func reset() {
        cache = AsyncCache()
    }

    @discardableResult
    static func refresh(client: MFITClient, today: Day, store: StrengthProgramStore = StrengthProgramStore(), notifies: Bool = true, force: Bool = false) async throws -> MFITProgramUpdate {
        let result = try await cache.fetch(for: StrengthProgramSyncConstants.cacheKey, ttl: StrengthProgramSyncConstants.cacheTTL, force: force) {
            try await fetch(client: client, today: today, store: store)
        }
        guard result.loaded else { return MFITProgramUpdate(cache: store.load(), changes: []) }
        if notifies, !result.value.changes.isEmpty, let changed { Task { @MainActor in await changed(result.value) } }
        return result.value
    }

    private static func fetch(client: MFITClient, today: Day, store: StrengthProgramStore) async throws -> MFITProgramUpdate {
        guard let fetched = try await client.currentProgram(today: today.iso) else {
            return MFITProgramUpdate(cache: store.clearProgram(), changes: [])
        }
        return store.refresh(with: fetched)
    }
}
