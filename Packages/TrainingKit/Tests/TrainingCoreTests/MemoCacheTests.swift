import Testing
@testable import TrainingCore

@Suite struct MemoCacheTests {
    @Test func sameKeyReusesTheValue() {
        let cache = MemoCache<Int, Int>(capacity: 2)
        var calls = 0
        let first = cache.value(for: 1) { calls += 1; return 10 }
        let second = cache.value(for: 1) { calls += 1; return 20 }
        #expect(first == 10)
        #expect(second == 10)
        #expect(calls == 1)
    }

    @Test func differentKeyComputesAgain() {
        let cache = MemoCache<[Int], Int>(capacity: 2)
        var calls = 0
        _ = cache.value(for: [1, 2]) { calls += 1; return 3 }
        let changed = cache.value(for: [1, 2, 3]) { calls += 1; return 6 }
        #expect(changed == 6)
        #expect(calls == 2)
    }

    @Test func oldestEntryLeavesWhenFull() {
        let cache = MemoCache<Int, Int>(capacity: 2)
        var calls = 0
        for key in [1, 2, 3, 1] { _ = cache.value(for: key) { calls += 1; return key } }
        #expect(calls == 4)
        _ = cache.value(for: 3) { calls += 1; return 3 }
        #expect(calls == 4)
    }
}
