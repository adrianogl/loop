import Foundation
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct IntroSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let size = CGSize(width: 393, height: 852)
    private static let headerOrigin = CGPoint(x: 68, y: 70)

    private static func landing() throws -> CGRect {
        let image = try #require(ImageRenderer(content: LoopWordmark(size: BrandConstants.logoFontSize)).uiImage)
        return CGRect(origin: headerOrigin, size: image.size)
    }

    private static func frame(time: Double, landing: CGRect, scheme: ColorScheme) -> some View {
        ZStack(alignment: .topLeading) {
            BrandColors.background
            LoopWordmark(size: BrandConstants.logoFontSize)
                .offset(x: landing.minX, y: landing.minY)
            IntroFrame(time: time, timeline: IntroTimeline(hasLanding: true), geometry: IntroGeometry(size: size), landing: landing)
        }
        .frame(width: size.width, height: size.height)
        .environment(\.colorScheme, scheme)
    }

    @Test func rendersEveryPhase() throws {
        let landing = try Self.landing()
        let timeline = IntroTimeline(hasLanding: true)
        let times = [
            ("0-inicio", 0.0), ("1-volta", timeline.lapStart + 0.4), ("2-encolhe", timeline.lettersStart),
            ("3-nome", timeline.flyStart), ("4-voo", timeline.flyStart + 0.3), ("5-pouso", timeline.landTime),
        ]
        for (name, time) in times {
            for scheme in [ColorScheme.dark, .light] {
                let renderer = ImageRenderer(content: Self.frame(time: time, landing: landing, scheme: scheme))
                renderer.scale = 2
                let data = try #require(renderer.uiImage?.pngData())
                #expect(!data.isEmpty)
                if let output = Self.output {
                    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
                    try data.write(to: output.appending(path: "intro-\(name)-\(scheme == .dark ? "escuro" : "claro").png"))
                }
            }
        }
    }

    @Test func landsOnTheReadinessOval() throws {
        let width = DSTrackOvalConstants.regularWidth
        let oval = CGRect(x: 24, y: 160, width: width, height: width * DSTrackOvalConstants.heightRatio)
        let timeline = IntroTimeline(hasLanding: true)
        let lanes = IntroTrackLanes(oval: oval)
        #expect(lanes.outer.midX == oval.midX)
        #expect(lanes.outer.width == oval.width - lanes.outerLineWidth)
        for (name, time) in [("4-cresce", timeline.flyStart + 0.3), ("5-oval", timeline.landTime)] {
            let view = ZStack(alignment: .topLeading) {
                BrandColors.background
                DSTrackOval(state: .score(68), width: width).offset(x: oval.minX, y: oval.minY)
                IntroFrame(time: time, timeline: timeline, geometry: IntroGeometry(size: Self.size), landing: nil, oval: oval)
            }
            .frame(width: Self.size.width, height: Self.size.height)
            .environment(\.colorScheme, .dark)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            let data = try #require(renderer.uiImage?.pngData())
            if let output = Self.output {
                try data.write(to: output.appending(path: "intro-\(name).png"))
            }
        }
    }
}
