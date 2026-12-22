import SwiftUI
import Testing
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct BlocksSectionSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static func render(_ name: String, run: SyntheticRun, workoutName: String) throws {
        let blocks = buildBlocks(run.structure, zones: SyntheticRun.zones)
        let kilometers = kilometerSplits(of: blocks, samples: run.samples, zones: SyntheticRun.zones)
        let bars = BlockBarScale.bars(blocks, kilometers: kilometers, zones: SyntheticRun.zones)
        for (device, width) in [("iphone", 440.0), ("ipad", 1_032)] {
            for scheme in [ColorScheme.light, .dark] {
                let view = BlocksSection(
                    blocks: blocks, bars: bars.blocks, kilometers: kilometers, kilometerBars: bars.kilometers, showsTarget: true, workoutName: workoutName
                )
                .padding(BrandConstants.screenPadding)
                .frame(width: width)
                .background(BrandColors.background)
                .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                let image = try #require(renderer.uiImage)
                if let output, let data = image.pngData() {
                    try data.write(to: output.appending(path: "blocos-\(name)-\(device)-\(scheme == .dark ? "escuro" : "claro").png"))
                }
            }
        }
    }

    @Test func rendersStridesAtTheEndOfTheEasyRun() throws {
        try Self.render("rodagem", run: .easyWithStrides, workoutName: "Rodagem 11 km")
    }

    @Test func rendersStridesInTheWarmupOfTheIntervals() throws {
        try Self.render("vo2", run: .vo2WithStrides, workoutName: "VO2 9 km")
    }

    @Test func rendersTheTargetOfEqualBlocks() throws {
        try Self.render("limiar", run: .equalBlocks, workoutName: "Limiar 12 km")
    }
}
