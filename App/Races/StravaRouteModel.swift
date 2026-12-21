import Foundation
import Metrics
import Observation
import RemoteSync

@MainActor @Observable final class StravaRouteModel {
    private typealias C = RacesConstants

    var link = ""
    private(set) var state = StravaRouteState.idle
    @ObservationIgnored private let client: StravaClient?

    init(client: StravaClient?, link: String = "", state: StravaRouteState = .idle) {
        self.client = client
        self.link = link
        self.state = state
    }

    func load() async {
        let text = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            state = .idle
            return
        }
        guard let client else {
            state = .failed(C.stravaRouteExpired)
            return
        }
        state = .loading
        let next: StravaRouteState
        do {
            next = .ready(try Self.preview(try await client.routeGPX(link: text)))
        } catch {
            next = .failed(Self.message(for: error))
        }
        guard !Task.isCancelled else { return }
        state = next
    }

    static func preview(_ data: Data) throws -> StravaRoutePreview {
        let profile = try gpxProfile(data)
        return StravaRoutePreview(
            data: data,
            name: gpxName(data) ?? C.stravaRouteUnnamed,
            meters: profile.last?.distance ?? 0,
            elevationGain: elevationGain(profile),
            profile: profile.map { GPXPoint(distance: $0.distance, altitude: $0.altitude) }
        )
    }

    static func message(for error: any Error) -> String {
        switch error {
        case GPXError.noElevation: C.gpxNoElevation
        case GPXError.invalidFile: C.gpxInvalid
        case StravaLinkError.invalidRouteLink: C.stravaRouteInvalid
        case StravaLinkError.routeUnavailable: C.stravaRouteUnavailable
        case StravaLinkError.sessionExpired, StravaLinkError.notConnected, StravaLinkError.unauthorized: C.stravaRouteExpired
        case StravaLinkError.retryLater: StravaConstants.retryLater
        default: C.stravaRouteFailed
        }
    }
}
