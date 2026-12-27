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
        let sections = WorkoutSectionBuilder.sections(blocks, kilometers: kilometers, workoutName: workoutName, samples: run.samples)
        for (device, width) in [("iphone", 440.0), ("ipad", 1_032)] {
            for scheme in [ColorScheme.light, .dark] {
                let view = BlocksSection(
                    blocks: blocks, sections: sections, showsTarget: true, workoutName: workoutName, expanded: Set(sections.map(\.id)), selection: sections.last(where: \.hasTiles)?.efforts.first?.id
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

    @Test(arguments: [("rodagem", 1), ("limiar", 3), ("final-forte", 7), ("vo2", 3)])
    func rendersTheTouchedBlock(name: String, index: Int) throws {
        let runs = [
            "rodagem": (StretchDetailFixtures.easy, "Rodagem 10 km"), "limiar": (StretchDetailFixtures.threshold, "Limiar 10 km"),
            "final-forte": (StretchDetailFixtures.strongFinish, "Longão 10 km"), "vo2": (DetailedNarrativeFixtures.twelve, "VO2 9 km"),
        ]
        let (run, title) = try #require(runs[name])
        let sections = StretchDetailFixtures.sections(run, name: title)
        let bar = sections.filter(\.hasTiles).flatMap(\.efforts)[index]
        for (device, width) in [("iphone", 440.0), ("ipad", 590), ("ipad-1590", 780)] {
            for scheme in [ColorScheme.light, .dark] {
                let view = VStack(alignment: .leading, spacing: DSSpacing.s6) {
                    WorkoutBarsChart(sections: sections, easyHeartRate: name == "rodagem" ? 137 ... 144 : nil)
                    WorkoutBarsChart(sections: sections, easyHeartRate: name == "rodagem" ? 137 ... 144 : nil, metric: .heartRate)
                    BlocksSection(
                        blocks: buildBlocks(run.structure, zones: SyntheticRun.zones), sections: sections, showsTarget: true, workoutName: title, selection: bar.id
                    )
                }
                .padding(BrandConstants.screenPadding)
                .frame(width: width)
                .background(BrandColors.background)
                .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                let image = try #require(renderer.uiImage)
                if let output = Self.output, let data = image.pngData() {
                    try data.write(to: output.appending(path: "tocado-\(name)-\(device)-\(scheme == .dark ? "escuro" : "claro").png"))
                }
            }
        }
    }
}
