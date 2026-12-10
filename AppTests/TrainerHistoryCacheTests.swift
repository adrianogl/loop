import Foundation
import Insights
import Storage
import SwiftData
import Testing
import TrainingCore
@testable import loop

@MainActor
@Suite struct TrainerHistoryCacheTests {
    private static let today = Day(year: 2026, month: 12, day: 10)

    private static func run(id: Int64, daysAgo: Int) -> ActivityRecord {
        let day = today.adding(days: -daysAgo)
        let start = Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 7))!
        return ActivityRecord(
            activityId: id, typeKey: "running", name: "Corrida", start: start, distance: 8_000, duration: 2_700,
            movingDuration: 2_700, localDay: day.iso
        )
    }

    private static func load(
        _ cache: TrainerHistoryCache, container: ModelContainer, day: Day = today, since: Day? = nil, count: inout Int
    ) async -> TrainerHistory {
        var loads = count
        let history = await cache.history(for: TrainerHistoryKey(day: day, since: since, weekStart: .current)) {
            loads += 1
            return TrainerHistoryLoader.load(container: container, today: day, since: since)
        }
        count = loads
        return history
    }

    @Test func unchangedStoreReusesTheHistory() async throws {
        let container = try TrainingSchema.container(inMemory: true)
        let context = ModelContext(container)
        context.insert(Self.run(id: 1, daysAgo: 2))
        try context.save()
        let cache = TrainerHistoryCache()
        var loads = 0

        let first = await Self.load(cache, container: container, count: &loads)
        let second = await Self.load(cache, container: container, count: &loads)

        #expect(loads == 1)
        #expect(first.runs.map(\.activityId) == [1])
        #expect(second.runs.map(\.activityId) == [1])
    }

    @Test func newActivityReloadsTheHistory() async throws {
        let container = try TrainingSchema.container(inMemory: true)
        let context = ModelContext(container)
        context.insert(Self.run(id: 1, daysAgo: 2))
        try context.save()
        let cache = TrainerHistoryCache()
        var loads = 0
        _ = await Self.load(cache, container: container, count: &loads)

        let sync = ModelContext(container)
        sync.insert(Self.run(id: 2, daysAgo: 0))
        try sync.save()
        let after = await Self.load(cache, container: container, count: &loads)

        #expect(loads == 2)
        #expect(after.runs.map(\.activityId).sorted() == [1, 2])
    }

    @Test func newDayOrSinceReloadsTheHistory() async throws {
        let container = try TrainingSchema.container(inMemory: true)
        let cache = TrainerHistoryCache(revision: { 0 })
        var loads = 0

        _ = await Self.load(cache, container: container, count: &loads)
        _ = await Self.load(cache, container: container, day: Self.today.adding(days: 1), count: &loads)
        _ = await Self.load(cache, container: container, day: Self.today.adding(days: 1), since: Self.today.adding(days: -60), count: &loads)
        _ = await Self.load(cache, container: container, day: Self.today.adding(days: 1), count: &loads)

        #expect(loads == 3)
    }
}
