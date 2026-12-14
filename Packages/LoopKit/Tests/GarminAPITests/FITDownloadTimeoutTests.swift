import Foundation
import Testing
@testable import GarminAPI

@Suite struct FITDownloadTimeoutTests {
    private func makeClient(responses: [StubTransport.Response]) -> (GarminClient, StubTransport) {
        let exp = Int(Date.now.timeIntervalSince1970) + 86_400 * 365
        let tokens = TokenProvider(
            apiKey: "k", baseURL: GarminEndpoints.base, transport: StubTransport([.ok(makeJWT(exp: exp))])
        )
        let stub = StubTransport(responses)
        return (GarminClient(tokens: tokens, transport: stub, sleep: { _ in }), stub)
    }

    @Test func fitDownloadUsesShortRequestTimeout() async throws {
        let (client, stub) = makeClient(responses: [.ok("PK")])
        _ = try await client.fitArchive(activityId: 1)
        #expect(stub.requests[0].timeoutInterval == GarminEndpoints.fitDownloadTimeoutSeconds)
    }

    @Test func otherRequestsKeepDefaultTimeout() async throws {
        let (client, stub) = makeClient(responses: [.ok("[]")])
        _ = try await client.activities(start: 0, limit: 1, from: nil, to: nil)
        #expect(stub.requests[0].timeoutInterval == URLRequest(url: GarminEndpoints.base).timeoutInterval)
    }
}
