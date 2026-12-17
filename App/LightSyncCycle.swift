struct LightSyncCycle: Equatable {
    private(set) var ran = false
    private(set) var succeeded = false

    mutating func record(ran syncRan: Bool, finished: Bool) {
        guard syncRan else { return }
        ran = true
        succeeded = succeeded || finished
    }

    mutating func close() -> LightSyncCycle {
        defer { self = LightSyncCycle() }
        return self
    }
}
