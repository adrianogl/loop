import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct WorkoutAnalysisCardSnapshotTests {
    private typealias F = WorkoutFeedbackFixtures
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    @Test func rendersTheFulfilledWorkout() throws {
        let previous = F.twoSeries.map { block in
            var block = block
            block.avgHeartRate = 165
            return block
        }
        let summary = F.summary(F.twoSeries, readiness: 40, previous: previous, context: F.context(next: F.planned(.easy, kilometers: 10), score: 92))
        let list = SummaryTopicBuilder.list(SummaryTopicInput(
            summary: summary, sections: WorkoutSectionBuilder.sections(F.twoSeries, kilometers: [:], workoutName: "VO2"), doneMeters: 9_000, plannedMeters: 9_000
        ))
        for (device, width) in [("iphone", 440.0), ("ipad", 700)] {
            for scheme in [ColorScheme.light, .dark] {
                let view = WorkoutAnalysisCard(topics: WrittenSummary(activityId: 1).topics(list.topics), more: WrittenSummary(activityId: 1).topics(list.more), next: summary.next, activityId: 1, goalEntries: [])
                    .padding(BrandConstants.screenPadding)
                    .frame(width: width)
                    .background(BrandColors.background)
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                let image = try #require(renderer.uiImage)
                if let output = Self.output, let data = image.pngData() {
                    try data.write(to: output.appending(path: "analise-\(device)-\(scheme == .dark ? "escuro" : "claro").png"))
                }
            }
        }
    }
}
