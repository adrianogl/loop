import Foundation
import GarminAPI
import Insights
import Storage
import SwiftUI
import Testing
import LoopCore
@testable import loop

@MainActor
@Suite struct TodayWorkoutCardSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static let plan = PlannedWorkout(id: 1, day: "2026-12-01", title: "Limiar 11 km", estimatedSeconds: nil, estimatedMeters: 11_000, steps: [
        PlannedStep(kind: .warmup, meters: 3_000, target: .pace(fastest: 304, slowest: 315)),
        PlannedStep(kind: .other, repeats: 8, children: [
            PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 244, slowest: 250)),
            PlannedStep(kind: .rest, seconds: 60),
        ]),
    ])

    @Test func prescribedCard() async throws {
        let today = Day(iso: "2026-12-01")!
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(),
            remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil),
            remoteDefaults: UserDefaults(suiteName: "TodayWorkoutCardSnapshotTests.\(UUID().uuidString)")!,
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false, today: { today }
        )
        let model = TodayModel(container: app.container, today: today)
        let card = TodayWorkoutCard(model: model, trainer: app.trainer, pick: TodayWorkoutPick(today: .garmin(Self.plan), tomorrow: nil))
        for (scheme, suffix) in [(ColorScheme.dark, ""), (.light, "-light")] {
            let content = card
                .environment(app)
                .padding(16)
                .frame(width: 390)
                .background(BrandColors.background)
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: content)
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            #expect(image.size.width == 390)
            if let output = Self.output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
                try data.write(to: output.appending(path: "today-workout-card\(suffix).png"))
            }
        }
    }
}
