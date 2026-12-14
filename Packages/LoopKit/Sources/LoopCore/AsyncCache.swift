import Foundation

public actor AsyncCache<Key: Hashable & Sendable, Value: Sendable> {
    private struct Entry {
        let value: Value
        let storedAt: Date
    }

    private var entries: [Key: Entry] = [:]
    private var inFlight: [Key: (id: UUID, task: Task<Value, Error>)] = [:]
    private let now: @Sendable () -> Date

    public init(now: @escaping @Sendable () -> Date = { .now }) {
        self.now = now
    }

    public func value(for key: Key, ttl: TimeInterval, force: Bool = false, load: @escaping @Sendable () async throws -> Value) async throws -> Value {
        try await fetch(for: key, ttl: ttl, force: force, load: load).value
    }

    public func fetch(for key: Key, ttl: TimeInterval, force: Bool = false, load: @escaping @Sendable () async throws -> Value) async throws -> (value: Value, loaded: Bool) {
        if !force, let entry = entries[key], now().timeIntervalSince(entry.storedAt) < ttl {
            return (entry.value, false)
        }
        if let running = inFlight[key] {
            return (try await running.task.value, false)
        }
        let id = UUID()
        let task = Task { try await load() }
        inFlight[key] = (id, task)
        do {
            let value = try await task.value
            if inFlight[key]?.id == id {
                entries[key] = Entry(value: value, storedAt: now())
                inFlight[key] = nil
            }
            return (value, true)
        } catch {
            if inFlight[key]?.id == id { inFlight[key] = nil }
            throw error
        }
    }

    public func invalidate(_ key: Key) {
        entries[key] = nil
        inFlight[key] = nil
    }

    public func invalidateAll() {
        entries.removeAll()
        inFlight.removeAll()
    }
}
