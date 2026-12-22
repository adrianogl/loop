import Foundation
import GarminAPI
import Insights
import LoopCore
import Storage
import SwiftData
import Synchronization
import Testing
@testable import loop

private final class SetsServer: Sendable {
    private let state = Mutex((asked: [Int64](), replies: [Int64: Result<Int, any Error>]()))

    init(_ replies: [Int64: Result<Int, any Error>]) {
        state.withLock { $0.replies = replies }
    }

    var asked: [Int64] { state.withLock { $0.asked } }

    func reply(_ id: Int64, _ result: Result<Int, any Error>) {
        state.withLock { $0.replies[id] = result }
    }

    func fetch(_ id: Int64) throws -> Int {
        try state.withLock { state in
            state.asked.append(id)
            return try (state.replies[id] ?? .success(0)).get()
        }
    }
}

@MainActor @Suite struct ProfileYearTests {
    private static let today = Day(iso: "2026-12-22")!

    private func container(_ workouts: [(id: Int64, daysAgo: Int)]) throws -> ModelContainer {
        let container = try TrainingSchema.container(inMemory: true)
        for workout in workouts {
            let day = Self.today.adding(days: -workout.daysAgo)
            let record = ActivityRecord(activityId: workout.id, typeKey: "strength_training", name: "Força", start: day.chartDate, distance: 0, duration: 2_700)
            record.localDay = day.iso
            container.mainContext.insert(record)
        }
        try container.mainContext.save()
        return container
    }

    private func url() -> URL {
        FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: ProfileYearConstants.fileName)
    }

    @Test func countsEachWorkoutOnceAndKeepsTheResult() async throws {
        let container = try container([(1, 10), (2, 5), (3, 2), (4, 1)])
        let server = SetsServer([1: .success(20), 2: .success(18), 3: .success(22), 4: .success(15)])
        let url = url()
        let year = ProfileYearModel(url: url, pause: .zero)
        await year.load(container: container, today: Self.today)
        #expect(year.sets == .hidden)

        await year.countSets(today: Self.today) { try server.fetch($0) }
        #expect(year.sets == .total(75))

        let reopened = ProfileYearModel(url: url, pause: .zero)
        await reopened.load(container: container, today: Self.today)
        await reopened.countSets(today: Self.today) { try server.fetch($0) }
        #expect(reopened.sets == .total(75))
        #expect(server.asked.sorted() == [1, 2, 3, 4])
    }

    @Test func rateLimitStopsWithoutShowingAPartialTotal() async throws {
        let container = try container((1...7).map { (Int64($0), 20 - $0) })
        let server = SetsServer([5: .failure(GarminAccountError.rateLimited)])
        let year = ProfileYearModel(url: url(), pause: .zero)
        await year.load(container: container, today: Self.today)

        await year.countSets(today: Self.today) { try server.fetch($0) }

        #expect(Set(server.asked) == [7, 6, 5])
        #expect(year.sets == .hidden)
    }

    @Test func oneFailureDoesNotBlockTheOthers() async throws {
        let container = try container((1...4).map { (Int64($0), 20 - $0) })
        let server = SetsServer([4: .failure(URLError(.timedOut)), 1: .failure(GarminAccountError.unexpectedResponse(status: 404)), 2: .success(10), 3: .success(12)])
        let year = ProfileYearModel(url: url(), pause: .zero)
        await year.load(container: container, today: Self.today)
        await year.countSets(today: Self.today) { try server.fetch($0) }
        #expect(year.counts == [3: 12, 2: 10, 1: 0])
        #expect(year.sets == .hidden)

        server.reply(4, .success(8))
        await year.countSets(today: Self.today) { try server.fetch($0) }
        #expect(year.sets == .total(30))
    }

    @Test func todayWorkoutIsCountedButNotStored() async throws {
        let container = try container([(1, 0)])
        let url = url()
        let year = ProfileYearModel(url: url, pause: .zero)
        await year.load(container: container, today: Self.today)
        await year.countSets(today: Self.today) { _ in 12 }
        #expect(year.sets == .total(12))
        #expect(JSONFileStore<StrengthSetCount>(url: url).read().isEmpty)
    }

    @Test func columnsAdaptToMissingSetsAndSingulars() {
        let totals = YearTotals(runKm: 2_355.4, runs: 1, runSeconds: 3_600, strengthDays: [1: Self.today], strengthSeconds: 7_200)
        #expect(ProfileYearText.spoken("Corrida", ProfileYearText.run(totals)) == "Corrida, 2.355 km, 1 corrida, 1 hora")
        #expect(ProfileYearText.strength(totals, sets: .total(935)).map(\.value) == ["935", "1", "2"])
        #expect(ProfileYearText.strength(totals, sets: .hidden).map(\.label) == ["treino", "horas"])
        #expect(ProfileYearText.spoken("Força", ProfileYearText.strength(totals, sets: .counting)) == "Força, contando séries, 1 treino, 2 horas")
    }
}
