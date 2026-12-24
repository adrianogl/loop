import Foundation
import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor
@Suite struct DSModalRuleTests {
    private static let presenters = ["DesignSystem/DSModal.swift", "Share/Studio/RaceShareView.swift", "Share/Studio/ShareStudioView.swift"]

    private static func sources() throws -> [String: String] {
        let app = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "App")
        let files = try #require(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
        var result: [String: String] = [:]
        for case let url as URL in files where url.pathExtension == "swift" {
            let parts = url.path().components(separatedBy: "/App/")
            result[parts.last ?? ""] = try String(contentsOf: url, encoding: .utf8)
        }
        return result
    }

    @Test func onlyTheDesignSystemPresentsModals() throws {
        let sources = try Self.sources()
        #expect(sources.count > 100)
        let direct = /\.(sheet|fullScreenCover|popover|alert|confirmationDialog)\s*\((isPresented|item|_|")/
        let offenders = sources.filter { !Self.presenters.contains($0.key) && $0.value.contains(direct) }.keys.sorted()
        #expect(offenders.isEmpty, "Use dsModal ou dsConfirmation: \(offenders)")
    }

    @Test func shareScreensOnlyPresentTheSystemSheet() throws {
        let sources = try Self.sources()
        for file in Self.presenters.dropFirst() {
            let source = try #require(sources[file])
            #expect(source.matches(of: /\.sheet\(/).count == 1)
            #expect(source.contains("ActivitySheet("))
        }
    }

    @Test func aModalInsideAModalOpensInTheSameWindow() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: ModalProbe())
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        var presented: UIViewController?
        for _ in 0..<60 where !ModalProbeLog.shared.stepShown {
            try await Task.sleep(for: .milliseconds(50))
            presented = host.presentedViewController
        }

        #expect(ModalProbeLog.shared.stepShown)
        #expect(presented != nil)
        #expect(presented?.presentedViewController == nil)
    }
}

@MainActor
private final class ModalProbeLog {
    static let shared = ModalProbeLog()
    var stepShown = false
}

private struct ModalProbe: View {
    @State private var shows = false

    var body: some View {
        Color.clear
            .onAppear { shows = true }
            .dsModal(isPresented: $shows) { ModalProbeRoot() }
    }
}

private struct ModalProbeRoot: View {
    @State private var shows = false

    var body: some View {
        DSModalStack {
            Text("raiz")
                .task {
                    try? await Task.sleep(for: .milliseconds(300))
                    shows = true
                }
                .dsModal(isPresented: $shows) {
                    DSModalStack { Text("etapa").onAppear { ModalProbeLog.shared.stepShown = true } }
                }
        }
    }
}
