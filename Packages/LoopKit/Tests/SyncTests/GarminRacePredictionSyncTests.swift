import Foundation
import GarminAPI
import Storage
import SwiftData
import Synchronization
import Testing
import LoopCore
@testable import Sync

private let today = Day(iso: "2026-11-08")!

private func records(in container: ModelContainer) throws -> [GarminRacePredictionRecord] {
    try ModelContext(container).fetch(FetchDescriptor<GarminRacePredictionRecord>(sortBy: [SortDescriptor(\.day)]))
}

@Suite struct GarminRacePredictionSyncTests {
    @Test func firstSyncAsksForTwoYearsAndLaterOnlyFromTheLastDayWithOverlap() {
        let first = GarminRacePredictionSync.fetchRange(lastDay: nil, today: today)
        let later = GarminRacePredictionSync.fetchRange(lastDay: today.adding(days: -10), today: today)

        #expect(first == today.adding(days: -731)...today)
        #expect(windows(from: first.lowerBound, to: first.upperBound, maxDays: 366).count == 2)
        #expect(later == today.adding(days: -13)...today)
        #expect(GarminRacePredictionSync.fetchRange(lastDay: today, today: today) == today.adding(days: -3)...today)
    }

    @Test func mergesIncrementallyWithoutDuplicatingDays() async throws {
        let container = try TrainingSchema.container(inMemory: true)
        let requested = Mutex<[ClosedRange<Day>]>([])

        try await GarminRacePredictionSync.sync(container: container, today: today) { from, to in
            requested.withLock { $0.append(from...to) }
            return [
                RacePredictionDTO(day: today.adding(days: -2), time5K: 1_210),
                RacePredictionDTO(day: today.adding(days: -1), time5K: 1_205, time10K: 2_500),
            ]
        }
        try await GarminRacePredictionSync.sync(container: container, today: today) { from, to in
            requested.withLock { $0.append(from...to) }
            return [
                RacePredictionDTO(day: today.adding(days: -1), time5K: 1_200, time10K: 2_490),
                RacePredictionDTO(day: today, time5K: 1_195),
            ]
        }

        let saved = try records(in: container)
        #expect(saved.map(\.day) == [today.adding(days: -2).iso, today.adding(days: -1).iso, today.iso])
        #expect(saved.map(\.time5K) == [1_210, 1_200, 1_195])
        #expect(saved[1].time10K == 2_490)
        #expect(requested.withLock { $0 } == [today.adding(days: -731)...today, today.adding(days: -4)...today])
    }

    @Test func failedFetchKeepsWhatWasSaved() async throws {
        let container = try TrainingSchema.container(inMemory: true)
        try await GarminRacePredictionSync.sync(container: container, today: today) { _, _ in
            [RacePredictionDTO(day: today, time5K: 1_200)]
        }

        await #expect(throws: GarminAPIError.self) {
            try await GarminRacePredictionSync.sync(container: container, today: today) { _, _ in
                throw GarminAPIError.server(status: 500)
            }
        }
        #expect(try records(in: container).map(\.time5K) == [1_200])
    }
}
