import Foundation
import GarminAPI
import Insights
import LoopCore
import Observation
import SwiftData

@MainActor @Observable final class ProfileYearModel {
    typealias Fetch = @Sendable (Int64) async throws -> Int

    private typealias C = ProfileYearConstants

    private(set) var totals: YearTotals?
    private(set) var counts: [Int64: Int] = [:]
    private(set) var isCounting = false
    @ObservationIgnored private let store: JSONFileStore<StrengthSetCount>
    @ObservationIgnored private let pause: Duration

    init(url: URL = AccountScope.current.strengthSetCountsURL, pause: Duration = C.batchPause) {
        store = JSONFileStore(url: url)
        self.pause = pause
    }

    var sets: ProfileYearSets {
        guard let totals else { return .hidden }
        if let total = strengthSetTotal(ids: totals.strengthDays.keys, counts: counts) { return .total(total) }
        return isCounting ? .counting : .hidden
    }

    static func fetch(_ client: GarminAccountClient) -> Fetch {
        { try await ExerciseSets.fetch(client: client, activityId: $0).count }
    }

    func load(container: ModelContainer, today: Day) async {
        let year = today.year
        totals = await Task.detached(priority: .userInitiated) {
            try? yearTotals(context: ModelContext(container), year: year)
        }.value ?? totals
        let stored = store.read()
        counts.merge(stored.map { ($0.activityId, $0.sets) }) { _, stored in stored }
    }

    func countSets(today: Day, fetch: Fetch?) async {
        guard let fetch, let totals, !isCounting else { return }
        var pending = totals.strengthDays.filter { counts[$0.key] == nil }.sorted { $0.value > $1.value }.map(\.key)
        guard !pending.isEmpty else { return }
        isCounting = true
        defer { isCounting = false }
        while !pending.isEmpty {
            let batch = Array(pending.prefix(C.batchSize))
            pending.removeFirst(batch.count)
            let outcomes = await Self.outcomes(batch, fetch: fetch)
            let found = outcomes.compactMap { if case .counted(let count) = $0 { count } else { nil } }
            save(found.filter { totals.strengthDays[$0.activityId].map { $0 < today } == true })
            counts.merge(found.map { ($0.activityId, $0.sets) }) { _, new in new }
            let blocked = outcomes.contains { if case .blocked = $0 { true } else { false } }
            guard !blocked, !found.isEmpty else { return }
            if !pending.isEmpty { try? await Task.sleep(for: pause) }
        }
    }

    private func save(_ found: [StrengthSetCount]) {
        guard !found.isEmpty else { return }
        _ = try? store.mutate { stored in
            let ids = Set(found.map(\.activityId))
            stored = stored.filter { !ids.contains($0.activityId) } + found
            return true
        }
    }

    nonisolated private static func outcomes(_ ids: [Int64], fetch: @escaping Fetch) async -> [StrengthSetOutcome] {
        await withTaskGroup(of: StrengthSetOutcome.self) { group in
            for id in ids {
                group.addTask {
                    do {
                        return .counted(StrengthSetCount(activityId: id, sets: try await fetch(id)))
                    } catch GarminAccountError.unexpectedResponse(status: C.missingStatus) {
                        return .counted(StrengthSetCount(activityId: id, sets: 0))
                    } catch GarminAccountError.rateLimited, GarminAccountError.sessionExpired {
                        return .blocked
                    } catch {
                        return .skipped
                    }
                }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }
    }
}
