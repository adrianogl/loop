import Foundation
import Testing
import LoopCore
@testable import GarminAPI

private final class FixedStore: GarminSessionStore {
    func load() throws -> GarminAccountSession? {
        GarminAccountSession(accessToken: "token", refreshToken: nil, clientId: "client", expiresAt: .distantFuture)
    }

    func save(_ session: GarminAccountSession) throws {}
}

private func fixture(_ name: String) throws -> Data {
    try Data(contentsOf: Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")!)
}

@Suite struct GarminRacePredictionsTests {
    @Test func parsesDailyPredictionsAndSkipsItemsWithoutDay() throws {
        let predictions = try GarminRacePredictions.parse(try fixture("racepredictions"))

        #expect(predictions == [
            RacePredictionDTO(day: Day(year: 2026, month: 1, day: 1), time5K: 1_200, time10K: 2_500, timeHalfMarathon: 5_500, timeMarathon: 12_000),
            RacePredictionDTO(day: Day(year: 2026, month: 1, day: 2), time5K: 1_200, time10K: 2_499),
        ])
    }

    @Test func acceptsSingleObjectAndEmptyBody() throws {
        let single = try GarminRacePredictions.parse(Data(#"{"calendarDate":"2026-01-03","time10K":2400}"#.utf8))

        #expect(single == [RacePredictionDTO(day: Day(year: 2026, month: 1, day: 3), time10K: 2_400)])
        #expect(try GarminRacePredictions.parse(Data()).isEmpty)
    }

    @Test func fetchesInWindowsOf366DaysWithTheProfileDisplayName() async throws {
        let stub = StubTransport([
            .ok(#"{"displayName":"abc-123"}"#),
            .ok(#"[{"calendarDate":"2025-01-01","time5K":1300}]"#),
            .ok(#"[{"calendarDate":"2026-01-01","time5K":1200}]"#),
        ])
        let client = GarminAccountClient(transport: stub, store: FixedStore())

        let predictions = try await GarminRacePredictions.daily(
            client: client, from: Day(year: 2025, month: 1, day: 1), to: Day(year: 2026, month: 12, day: 31)
        )

        #expect(predictions.map(\.time5K) == [1_300, 1_200])
        #expect(stub.getPaths == [
            "/userprofile-service/socialProfile",
            "/metrics-service/metrics/racepredictions/daily/abc-123",
            "/metrics-service/metrics/racepredictions/daily/abc-123",
        ])
        let queries = stub.requests.dropFirst().compactMap { $0.url?.query }
        #expect(queries == [
            "fromCalendarDate=2025-01-01&toCalendarDate=2026-01-01",
            "fromCalendarDate=2026-01-02&toCalendarDate=2026-12-31",
        ])
    }

    @Test func profileWithoutDisplayNameFails() async throws {
        let client = GarminAccountClient(transport: StubTransport([.ok("{}")]), store: FixedStore())

        await #expect(throws: GarminAPIError.self) {
            try await GarminRacePredictions.daily(client: client, from: Day(year: 2026, month: 1, day: 1), to: Day(year: 2026, month: 1, day: 2))
        }
    }
}
