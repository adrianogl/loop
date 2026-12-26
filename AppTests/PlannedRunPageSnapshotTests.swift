import GarminAPI
import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct PlannedRunPageSnapshotTests {
    private typealias F = PlannedRunFixtures
    private typealias Render = TrainerPlannedDaySnapshotTests
    private static let sizes: [(name: String, size: CGSize, sizeClass: UIUserInterfaceSizeClass)] = [
        ("ipad-1192", CGSize(width: 1_192, height: 1_000), .regular), ("ipad-1590", CGSize(width: 1_590, height: 1_000), .regular),
        ("iphone-440", CGSize(width: 440, height: 1_700), .compact),
    ]

    @Test func pagesRender() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let done = CompletedCheck(kilometers: 10, paceSecondsPerKm: 254, averageHeartRate: 151, fadeSecondsPerKm: 1, isBlocks: true)
        let cases: [(name: String, plan: PlannedWorkout, completed: CompletedCheck?)] = [
            ("limiar", F.threshold, nil), ("rodagem", F.easy, nil), ("sem-ritmo", F.withoutPace, nil), ("prova", F.race, nil), ("strides", F.strides, nil),
            ("feito", F.threshold, done),
        ]
        for item in cases {
            let fade = GelPlanner.input(plan: item.plan, isLong: PlannedBriefingBuilder.kind(item.plan) == .long, fade: nil).flatMap(GelPlanner.plan)
            for device in Self.sizes {
                let page = PlannedRunPage(
                    data: F.page(item.plan), briefing: F.briefing(item.plan, completed: item.completed), gel: fade, showsChat: true,
                    width: device.size.width - BrandConstants.screenPadding * 2
                )
                let screen = NavigationStack {
                    ScrollView { page.padding(.horizontal, BrandConstants.screenPadding).padding(.top, DSSpacing.s2) }
                        .background(BrandBackground())
                        .navigationBarTitleDisplayMode(.inline)
                        .navigationTitle(TrainerText.longDate(F.day))
                }
                try await Render.render(screen, name: "garmin-\(item.name)-\(device.name)", dir: dir, size: device.size, sizeClass: device.sizeClass)
            }
        }
    }

    @Test func screenMeasuresTheContainer() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let app = try await Render.app(Render.plan(), missing: nil)
        for device in Self.sizes {
            let screen = NavigationStack { PlannedWorkoutDetailView(plan: F.threshold, week: [F.threshold]) }
            try await Render.render(
                screen.environment(app).modelContainer(app.container), name: "garmin-tela-\(device.name)", dir: dir, size: device.size, sizeClass: device.sizeClass
            )
        }
    }
}
