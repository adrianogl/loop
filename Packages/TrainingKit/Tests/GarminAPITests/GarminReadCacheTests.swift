import Foundation
import Testing
import TrainingCore
@testable import GarminAPI

private struct CacheStore: GarminSessionStore {
    func load() throws -> GarminAccountSession? {
        GarminAccountSession(accessToken: "token", refreshToken: "refresh", clientId: "C", expiresAt: .distantFuture)
    }

    func save(_ session: GarminAccountSession) throws {}
}

@Suite struct GarminReadCacheTests {
    private static let calendarJSON = #"{"calendarItems": []}"#
    private let day = Day(iso: "2026-12-10")!

    @Test func calendarIsReusedAndSharedBetweenConcurrentReads() async throws {
        let stub = StubTransport([.ok(Self.calendarJSON)])
        let client = GarminAccountClient(transport: stub, store: CacheStore())
        async let first = PlannedWorkouts.fetch(client: client, from: day, through: day)
        async let second = PlannedWorkouts.fetch(client: client, from: day, through: day)
        _ = try await (first, second)
        _ = try await PlannedWorkouts.fetch(client: client, from: day, through: day)
        #expect(stub.getPaths.count == 1)
    }

    @Test func scheduledReadsBypassTheCache() async throws {
        let stub = StubTransport([.ok(Self.calendarJSON), .ok(Self.calendarJSON)])
        let client = GarminAccountClient(transport: stub, store: CacheStore())
        _ = try await PlannedWorkouts.fetch(client: client, from: day, through: day)
        _ = try await PlannedWorkouts.scheduledWorkouts(client: client, from: day, through: day)
        #expect(stub.getPaths.count == 2)
    }

    @Test func uploadInvalidatesTheCalendar() async throws {
        let stub = StubTransport([.ok(Self.calendarJSON), .ok(#"{"workoutId": 55}"#), .ok("{}"), .ok(Self.calendarJSON)])
        let client = GarminAccountClient(transport: stub, store: CacheStore())
        _ = try await PlannedWorkouts.fetch(client: client, from: day, through: day)
        _ = try await GarminPlannedUpload.create(client: client, body: Data("{}".utf8), day: day)
        _ = try await PlannedWorkouts.fetch(client: client, from: day, through: day)
        #expect(stub.getPaths.count == 2)
    }
}
