import Foundation
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct InstalledNoticeSnapshotTests {
    @Test func cardRenders() throws {
        let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
        let card = InstalledCard(version: "1.86.0", highlights: [AppHighlight(title: "Treinos mostra uma semana por vez", detail: "A aba abre só a semana em andamento. Quando os treinos dela acabam, a próxima entra no lugar.", place: "treinos")], day: "2026-12-07")
        for scheme in [ColorScheme.light, .dark] {
            let screen = InstalledNotice(card: card, open: { _ in }, dismiss: {}).padding(16).frame(width: 390).background(BrandColors.background).environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: screen)
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            if let output, let data = image.pngData() {
                try data.write(to: output.appending(path: "installed-\(scheme == .dark ? "dark" : "light").png"))
            }
        }
    }
}
