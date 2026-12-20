import Foundation
import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor
@Suite struct AppUpdateSnapshotTests {
    @Test func versionSectionRenders() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let current = AppVersionSummary(installed: "1.31.0", latest: "1.31.0", hasUpdate: false, entries: [AppVersionEntry(version: "1.31.0", day: "2026-11-21", highlights: [AppHighlight(title: "Recorde pessoal em destaque", detail: "A corrida com recorde ganha o selo dourado na lista.", place: "treinos"), AppHighlight(title: "Meta cumprida na lista e no aviso")])])
        let behind = AppVersionSummary(installed: "1.30.0", latest: "1.31.0", hasUpdate: true, entries: [AppVersionEntry(version: "1.31.0", day: nil, highlights: [AppHighlight(title: "Recorde pessoal em destaque")])])
        let form = List {
            SettingsVersionSection(summary: current, build: "43")
            SettingsVersionSection(summary: behind, build: "42")
        }
        .scrollContentBackground(.hidden)
        .background(BrandColors.background)
        .environment(\.colorScheme, .dark)
        let host = UIHostingController(rootView: form)
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 440, height: 700)
        window.rootViewController = host
        window.makeKeyAndVisible()
        try await Task.sleep(for: .milliseconds(800))
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        try image.pngData()?.write(to: URL(filePath: dir).appending(path: "settings-version.png"))
        window.isHidden = true
    }
}
