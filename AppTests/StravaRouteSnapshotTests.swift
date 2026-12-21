import Foundation
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct StravaRouteSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let link = "https://www.strava.com/routes/3564996948083718362"

    private func gpx() -> Data {
        var text = "<gpx><trk><name>Meia da cidade</name><trkseg>"
        for index in 0...210 {
            let altitude = 760 + 18 * sin(Double(index) / 14) + Double(index % 9)
            text += #"<trkpt lat="\#(-23.55 + Double(index) * 0.0009)" lon="-46.63"><ele>\#(altitude)</ele></trkpt>"#
        }
        return Data((text + "</trkseg></trk></gpx>").utf8)
    }

    private func render(_ name: String, state: StravaRouteState) throws {
        for scheme in [ColorScheme.dark, .light] {
            let view = StravaRouteForm(model: StravaRouteModel(client: nil, link: Self.link, state: state)) { _ in }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.vertical, 24)
                .frame(width: 390, alignment: .topLeading)
                .background(BrandColors.background)
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            let data = try #require(renderer.uiImage?.pngData())
            #expect(!data.isEmpty)
            if let output = Self.output {
                try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
                try data.write(to: output.appending(path: "strava-rota-\(name)-\(scheme == .dark ? "escuro" : "claro").png"))
            }
        }
    }

    @Test func rendersRouteSheetStates() throws {
        try render("previa", state: .ready(try StravaRouteModel.preview(gpx())))
        try render("privada", state: .failed(RacesConstants.stravaRouteUnavailable))
    }
}
