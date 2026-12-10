import Foundation
import Synchronization
import Testing
@testable import TrainingCore

private final class Clock: Sendable {
    private let current = Mutex(Date(timeIntervalSince1970: 0))
    var now: Date { current.withLock { $0 } }
    func advance(_ seconds: TimeInterval) { current.withLock { $0 = $0.addingTimeInterval(seconds) } }
}

private final class Counter: Sendable {
    private let value = Mutex(0)
    var count: Int { value.withLock { $0 } }
    func next() -> Int { value.withLock { $0 += 1; return $0 } }
}

@Suite struct AsyncCacheTests {
    @Test func invalidatingOneKeyKeepsAnotherKeyLoading() async throws {
        let counter = Counter()
        let cache = AsyncCache<String, Int>()
        async let slow = cache.value(for: "a", ttl: 60) {
            try await Task.sleep(for: .milliseconds(100))
            return counter.next()
        }
        try await Task.sleep(for: .milliseconds(20))
        await cache.invalidate("b")
        let first = try await slow
        let second = try await cache.value(for: "a", ttl: 60) { counter.next() }
        let forced = try await cache.value(for: "a", ttl: 60, force: true) { counter.next() }
        #expect(first == 1)
        #expect(second == 1)
        #expect(forced == 2)
    }

    @Test func reusesValueWithinTTL() async throws {
        let clock = Clock()
        let counter = Counter()
        let cache = AsyncCache<String, Int>(now: { clock.now })
        let first = try await cache.value(for: "a", ttl: 60) { counter.next() }
        clock.advance(30)
        let second = try await cache.value(for: "a", ttl: 60) { counter.next() }
        #expect(first == 1)
        #expect(second == 1)
        #expect(counter.count == 1)
    }

    @Test func reloadsAfterTTL() async throws {
        let clock = Clock()
        let counter = Counter()
        let cache = AsyncCache<String, Int>(now: { clock.now })
        _ = try await cache.value(for: "a", ttl: 60) { counter.next() }
        clock.advance(61)
        let value = try await cache.value(for: "a", ttl: 60) { counter.next() }
        #expect(value == 2)
    }

    @Test func forceSkipsFreshEntry() async throws {
        let counter = Counter()
        let cache = AsyncCache<String, Int>()
        _ = try await cache.value(for: "a", ttl: 60) { counter.next() }
        let value = try await cache.value(for: "a", ttl: 60, force: true) { counter.next() }
        #expect(value == 2)
    }

    @Test func concurrentCallsShareOneLoad() async throws {
        let counter = Counter()
        let cache = AsyncCache<String, Int>()
        let results = try await withThrowingTaskGroup(of: Int.self) { group in
            for _ in 0..<5 {
                group.addTask {
                    try await cache.value(for: "a", ttl: 60, force: true) {
                        try await Task.sleep(for: .milliseconds(50))
                        return counter.next()
                    }
                }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }
        #expect(counter.count == 1)
        #expect(Set(results) == [1])
    }

    @Test func onlyOneCallerReportsLoaded() async throws {
        let cache = AsyncCache<String, Int>()
        let first = try await cache.fetch(for: "a", ttl: 60) { 1 }
        let second = try await cache.fetch(for: "a", ttl: 60) { 2 }
        #expect(first.loaded)
        #expect(!second.loaded)
    }

    @Test func invalidateForcesReload() async throws {
        let counter = Counter()
        let cache = AsyncCache<String, Int>()
        _ = try await cache.value(for: "a", ttl: 60) { counter.next() }
        await cache.invalidateAll()
        let value = try await cache.value(for: "a", ttl: 60) { counter.next() }
        #expect(value == 2)
    }

    @Test func failureIsNotCached() async throws {
        let counter = Counter()
        let cache = AsyncCache<String, Int>()
        await #expect(throws: URLError.self) {
            try await cache.value(for: "a", ttl: 60) { throw URLError(.badServerResponse) }
        }
        let value = try await cache.value(for: "a", ttl: 60) { counter.next() }
        #expect(value == 1)
    }
}
