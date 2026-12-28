import Foundation
import Insights
import LoopCore
import SwiftUI
import Testing
@testable import loop

@MainActor @Suite struct TodayRaceBlockSnapshotTests {
    private static let raceDay = Day(iso: "2027-04-04")!

    private static func race(goal: Double?) -> TargetRaceSummary {
        let id = UUID()
        return TargetRaceSummary(
            id: id, name: "Prova", day: raceDay, meters: 15_000, predictionSeconds: 3_710,
            goal: goal.map {
                GoalStanding(id: id, distanceKm: 15, targetSeconds: $0, race: GoalStandingRace(name: "Prova", day: raceDay), progress: .time(today: 3_710, target: $0))
            }
        )
    }

    @Test(arguments: [
        ("com-meta", "2026-12-28", 3_600, DynamicTypeSize.large), ("sem-meta", "2026-12-28", nil, .large),
        ("semana-da-prova", "2027-03-30", 3_600, .large), ("acessibilidade", "2026-12-28", 3_600, .accessibility3),
    ] as [(String, String, Double?, DynamicTypeSize)])
    func block(name: String, today: String, goal: Double?, size: DynamicTypeSize) throws {
        for (scheme, suffix) in [(ColorScheme.dark, "escuro"), (.light, "claro")] {
            let view = TodayRaceBlock(race: Self.race(goal: goal), today: Day(iso: today)!) {}
                .padding(16)
                .frame(width: 390)
                .background(BrandColors.background)
                .environment(\.colorScheme, scheme)
                .environment(\.dynamicTypeSize, size)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            #expect(image.size.width == 390)
            #expect(image.size.height > 100)
            if let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"], let data = image.pngData() {
                try data.write(to: URL(filePath: output).appending(path: "prova-\(name)-\(suffix).png"))
            }
        }
    }
}
