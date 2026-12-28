import Foundation
import Insights
import LoopCore
import SwiftUI
import Testing
@testable import loop

@MainActor @Suite struct SidebarRaceCardSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0) }

    @Test(arguments: [("longe", "2026-12-28"), ("semana-da-prova", "2027-03-30"), ("amanha", "2027-04-03"), ("dia", "2027-04-04")])
    func card(name: String, today: String) throws {
        let race = TargetRaceSummary(
            id: UUID(), name: "Corrida da Ponte", day: Day(iso: "2027-04-04")!, meters: 15_000, predictionSeconds: 3_720, goal: nil
        )
        for scheme in [ColorScheme.light, .dark] {
            let card = SidebarRaceCard(race: race, today: Day(iso: today)!)
            let renderer = ImageRenderer(content: card.padding(12).frame(width: 290).background(BrandColors.background).environment(\.colorScheme, scheme))
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            #expect(image.size.width == 290)
            if let output = Self.output { try image.pngData()?.write(to: output.appending(path: "\(name)-\(scheme == .dark ? "escuro" : "claro").png")) }
        }
    }
}
