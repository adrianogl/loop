import SwiftUI
import Testing
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct SessionEffortSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static func write(_ name: String, _ view: some View, width: CGFloat, scheme: ColorScheme) throws {
        let content = view
            .padding(BrandConstants.screenPadding)
            .frame(width: width)
            .background(BrandColors.background)
            .environment(\.colorScheme, scheme)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let image = try #require(renderer.uiImage)
        if let output, let data = image.pngData() { try data.write(to: output.appending(path: "esforco-\(name).png")) }
    }

    @Test(arguments: ["continua", "iguais", "diferentes", "curtos"])
    func rendersEachKind(name: String) throws {
        let runs = ["continua": SyntheticRun.easyWithStrides, "iguais": .equalBlocks, "diferentes": .strongFinish, "curtos": .shortRepeats]
        let review = try #require(runs[name]?.review)
        for (device, width) in [("iphone", 440.0), ("ipad", 1_032)] {
            for scheme in [ColorScheme.light, .dark] {
                let suffix = "\(name)-\(device)-\(scheme == .dark ? "escuro" : "claro")"
                try Self.write(suffix, SessionEffortSection(review: review), width: width, scheme: scheme)
                let other: EffortMetric = review.kind == .shortRepeats ? .heartRate : .pace
                try Self.write(suffix + "-outro", SessionEffortSection(review: review, metric: other), width: width, scheme: scheme)
            }
        }
        try Self.write("\(name)-texto-grande", SessionEffortSection(review: review).environment(\.dynamicTypeSize, .accessibility3), width: 440, scheme: .dark)
        try Self.write("\(name)-texto-xl", SessionEffortSection(review: review).environment(\.dynamicTypeSize, .xLarge), width: 375, scheme: .dark)
        try Self.write("\(name)-texto-xxxl", SessionEffortSection(review: review).environment(\.dynamicTypeSize, .xxxLarge), width: 393, scheme: .dark)
    }

    @Test func rendersTheZonesNote() throws {
        let ruler = try #require(ZoneRulerData.make(
            watchZones: .init(floors: [100, 133, 141, 150, 161]), watchSeconds: [100, 300, 2_300, 280, 0], thresholdHeartRate: 162, thresholdSeconds: [360, 1_400, 1_220, 0, 0]
        ))
        #expect(ruler.note == "As zonas do seu relógio estão 4 bpm abaixo das calculadas pelo limiar. Por elas, este treino teria 77% em Z3.")
        try Self.write("zonas", ZoneRuler(data: ruler), width: 440, scheme: .dark)
    }
}
