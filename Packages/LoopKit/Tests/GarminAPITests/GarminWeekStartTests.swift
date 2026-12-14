import Foundation
import Testing
@testable import GarminAPI

private final class FixedStore: GarminSessionStore {
    func load() throws -> GarminAccountSession? {
        GarminAccountSession(accessToken: "token", refreshToken: nil, clientId: "client", expiresAt: .distantFuture)
    }

    func save(_ session: GarminAccountSession) throws {}
}

private func settings(_ day: String, id: Int) -> String {
    #"{"preferredLocale":"pt_BR","measurementSystem":"metric","firstDayOfWeek":{"dayId":\#(id),"dayName":"\#(day)","sortOrder":\#(id),"isPossibleFirstDay":true},"timeZone":"America/Sao_Paulo"}"#
}

@Suite struct GarminWeekStartTests {
    @Test func readsTheFirstDayOfTheAccount() async throws {
        let stub = StubTransport([.ok(settings("sunday", id: 2))])

        let start = try await GarminWeekStart.fetch(client: GarminAccountClient(transport: stub, store: FixedStore()))

        #expect(start == .sunday)
        #expect(stub.getPaths == ["/userprofile-service/userprofile/settings"])
    }

    @Test func savesTheWholeSettingsWithOnlyTheFirstDayChanged() async throws {
        let stub = StubTransport([.ok(settings("sunday", id: 2)), .ok(""), .ok(settings("monday", id: 3))])

        try await GarminWeekStart.save(.monday, client: GarminAccountClient(transport: stub, store: FixedStore()))

        #expect(stub.requests.map { $0.httpMethod ?? "" } == ["GET", "PUT", "GET"])
        let sent = try #require(JSONSerialization.jsonObject(with: stub.requests[1].httpBody ?? Data()) as? [String: Any])
        let day = try #require(sent["firstDayOfWeek"] as? [String: Any])
        #expect(day["dayName"] as? String == "monday")
        #expect(day["dayId"] as? Int == 3)
        #expect(day["sortOrder"] as? Int == 3)
        #expect(sent["preferredLocale"] as? String == "pt_BR")
        #expect(sent["timeZone"] as? String == "America/Sao_Paulo")
    }

    @Test func sameDaySkipsTheWrite() async throws {
        let stub = StubTransport([.ok(settings("monday", id: 3))])

        try await GarminWeekStart.save(.monday, client: GarminAccountClient(transport: stub, store: FixedStore()))

        #expect(stub.requests.map { $0.httpMethod ?? "" } == ["GET"])
    }

    @Test func writeIgnoredByGarminFails() async throws {
        let stub = StubTransport([.ok(settings("sunday", id: 2)), .ok(""), .ok(settings("sunday", id: 2))])

        await #expect(throws: GarminWeekStartError.notApplied) {
            try await GarminWeekStart.save(.monday, client: GarminAccountClient(transport: stub, store: FixedStore()))
        }
    }

    @Test func rejectedWriteSurfacesTheStatus() async throws {
        let stub = StubTransport([.ok(settings("sunday", id: 2)), .status(403, "")])

        await #expect(throws: GarminAccountError.unexpectedResponse(status: 403)) {
            try await GarminWeekStart.save(.monday, client: GarminAccountClient(transport: stub, store: FixedStore()))
        }
    }

    @Test func unknownPayloadIsUnreadable() async throws {
        let stub = StubTransport([.ok(#"{"preferredLocale":"pt_BR"}"#)])

        await #expect(throws: GarminWeekStartError.unreadable) {
            try await GarminWeekStart.fetch(client: GarminAccountClient(transport: stub, store: FixedStore()))
        }
    }
}
