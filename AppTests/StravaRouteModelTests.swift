import Foundation
import Metrics
import RemoteSync
import Testing
@testable import loop

@MainActor @Suite struct StravaRouteModelTests {
    private let gpx = Data("""
    <gpx><trk><name>Meia da cidade</name><trkseg>
    <trkpt lat="0.000" lon="0.0"><ele>10</ele></trkpt>
    <trkpt lat="0.001" lon="0.0"><ele>18</ele></trkpt>
    <trkpt lat="0.002" lon="0.0"><ele>14</ele></trkpt>
    </trkseg></trk></gpx>
    """.utf8)

    @Test func previewReadsNameDistanceAndClimb() throws {
        let preview = try StravaRouteModel.preview(gpx)

        #expect(preview.name == "Meia da cidade")
        #expect(abs(preview.meters - 222.4) < 1)
        #expect(preview.elevationGain == 8)
        #expect(preview.profile.count == 3)
        #expect(preview.data == gpx)
    }

    @Test func eachFailureHasItsMessage() {
        #expect(StravaRouteModel.message(for: StravaLinkError.invalidRouteLink) == RacesConstants.stravaRouteInvalid)
        #expect(StravaRouteModel.message(for: StravaLinkError.routeUnavailable) == RacesConstants.stravaRouteUnavailable)
        #expect(StravaRouteModel.message(for: StravaLinkError.sessionExpired) == RacesConstants.stravaRouteExpired)
        #expect(StravaRouteModel.message(for: StravaLinkError.retryLater) == StravaConstants.retryLater)
        #expect(StravaRouteModel.message(for: GPXError.noElevation) == RacesConstants.gpxNoElevation)
        #expect(StravaRouteModel.message(for: URLError(.timedOut)) == RacesConstants.stravaRouteFailed)
    }

    @Test func emptyLinkStaysIdleAndMissingClientAsksToReconnect() async {
        let model = StravaRouteModel(client: nil)
        await model.load()
        #expect(model.state == .idle)

        model.link = "https://www.strava.com/routes/1"
        await model.load()
        #expect(model.state == .failed(RacesConstants.stravaRouteExpired))
    }
}
