import Synchronization

public final class MemoCache<Key: Hashable & Sendable, Value: Sendable>: Sendable {
    private let entries = Mutex<[(key: Key, value: Value)]>([])
    private let capacity: Int

    public init(capacity: Int) {
        self.capacity = max(capacity, 1)
    }

    public func value(for key: Key, compute: () -> Value) -> Value {
        if let hit = entries.withLock({ $0.first { $0.key == key }?.value }) { return hit }
        let value = compute()
        entries.withLock { entries in
            entries.removeAll { $0.key == key }
            entries.append((key, value))
            if entries.count > capacity { entries.removeFirst(entries.count - capacity) }
        }
        return value
    }

    public func removeAll() {
        entries.withLock { $0.removeAll() }
    }
}
