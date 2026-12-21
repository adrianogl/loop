import Foundation
import Testing
@testable import RemoteSync

@Suite struct StravaClientTests {
    private func client(_ transport: ScriptedTransport) -> StravaClient {
        StravaClient(baseURL: URL(string: "https://sync.example.test")!, token: "sessao", transport: transport)
    }

    @Test func connectURLReadsTheAuthorizeAddress() async throws {
        let transport = ScriptedTransport([.json(200, #"{"url":"https://www.strava.com/oauth/authorize?state=x"}"#)])

        let url = try await client(transport).connectURL()

        #expect(url.host() == "www.strava.com")
        #expect(transport.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer sessao")
    }

    @Test func statusAndToggleDecode() async throws {
        let transport = ScriptedTransport([
            .json(200, #"{"connected":true,"athleteName":"Adriano G","format":"B","enabled":true}"#),
            .json(200, #"{"connected":true,"athleteName":"Adriano G","format":"B","enabled":false}"#),
        ])

        let status = try await client(transport).status()
        let off = try await client(transport).setEnabled(false)

        #expect(status == StravaStatus(connected: true, athleteName: "Adriano G", format: "B", enabled: true))
        #expect(off.enabled == false)
        #expect(transport.requests.last?.httpMethod == "PATCH")
    }

    @Test func describeSendsTheBodyAndMapsEveryOutcome() async throws {
        let outcomes = ["posted", "updated", "not_found", "edited_by_user", "disabled", "retry_later"]
        let transport = ScriptedTransport(outcomes.map { .json(200, #"{"status":"\#($0)"}"#) })
        let request = StravaDescribeRequest(
            activityId: "7",
            startTime: Date(timeIntervalSince1970: 1_700_000_000),
            elapsedSeconds: 2_700,
            distanceMeters: 10_000,
            text: "Rodagem | 10,0 km @ 4:30/km\nvia https://loop.aglv.dev"
        )

        var results: [StravaDescribeOutcome] = []
        for _ in outcomes { results.append(try await client(transport).describe(request)) }

        #expect(results == [.posted, .updated, .notFound, .editedByUser, .disabled, .retryLater])
        let sent = try JSONSerialization.jsonObject(with: transport.requests[0].httpBody ?? Data()) as? [String: Any]
        #expect(sent?["activityId"] as? String == "7")
        #expect(sent?["startTime"] as? String == "2023-11-14T22:13:20.000Z")
        #expect(sent?["distanceMeters"] as? Double == 10_000)
    }

    @Test func errorsMapToLinkErrors() {
        #expect(StravaClient.error(status: 503, body: Data(#"{"error":"strava_not_configured"}"#.utf8)) == .notConfigured)
        #expect(StravaClient.error(status: 409, body: Data(#"{"error":"strava_session_expired"}"#.utf8)) == .sessionExpired)
        #expect(StravaClient.error(status: 401, body: Data()) == .unauthorized)
    }

    @Test func routeGPXSendsTheEncodedLinkAndReturnsTheFile() async throws {
        let gpx = "<gpx><rte><name>Rota</name></rte></gpx>"
        let transport = ScriptedTransport([.json(200, gpx), .json(200, #"{"status":"retry_later"}"#)])
        let link = "https://www.strava.com/routes/3564996948083718362?utm_medium=web&x=1"

        let data = try await client(transport).routeGPX(link: link)
        await #expect(throws: StravaLinkError.retryLater) { try await client(transport).routeGPX(link: link) }

        #expect(String(decoding: data, as: UTF8.self) == gpx)
        let query = URLComponents(url: try #require(transport.requests.first?.url), resolvingAgainstBaseURL: false)?.queryItems
        #expect(query?.first { $0.name == "link" }?.value == link)
    }

    @Test func routeErrorsMapToLinkErrors() {
        #expect(StravaClient.error(status: 400, body: Data(#"{"error":"invalid_route_link"}"#.utf8)) == .invalidRouteLink)
        #expect(StravaClient.error(status: 404, body: Data(#"{"error":"strava_route_unavailable"}"#.utf8)) == .routeUnavailable)
    }
}
