import Foundation
import Insights
import LoopCore
import RemoteSync
import Storage
import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor
@Suite struct MFITPauseSectionTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let today = Day(year: 2026, month: 12, day: 22)

    private func makeApp() throws -> AppModel {
        let today = Self.today
        return try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(),
            remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil), mfitTokenStore: MemoryKeyStore("token"),
            remoteDefaults: UserDefaults(suiteName: "MFITPauseSectionTests.\(UUID().uuidString)")!,
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false, today: { today }
        )
    }

    @Test func pausingHidesMFITSessionsAndResumingBringsThemBack() async throws {
        let app = try makeApp()
        await app.trainer.saveStrength([TrainerStrengthSession(weekday: 3, group: .lower, legLoad: .heavy, name: "MMII", source: .mfit)])
        let start = app.trainer.currentDay
        let end = start.adding(days: 21)
        #expect(app.trainer.strengthSessions.count == 1)

        app.setMFITPaused(true, until: end)
        #expect(app.moreConnectionState(.mfit) == .paused)
        #expect(app.trainer.strengthSessions.isEmpty)
        #expect(app.trainer.storedMFITSessions.count == 1)
        #expect((0..<7).allSatisfy { app.trainer.mfitSessions(on: start.isoWeekStart.adding(days: $0)).isEmpty })
        #expect((0..<7).flatMap { app.trainer.mfitSessions(on: end.adding(days: $0)) }.count == 1)

        app.setMFITPaused(false)
        #expect(app.moreConnectionState(.mfit) == .connected)
        #expect(app.trainer.strengthSessions.count == 1)
        await app.trainer.saveStrength([])
    }

    @Test func sectionRendersBothStates() async throws {
        for (paused, name) in [(false, "on"), (true, "paused")] {
            for (style, suffix) in [(UIUserInterfaceStyle.dark, "dark"), (.light, "light")] {
                let app = try makeApp()
                if paused { app.setMFITPaused(true, until: MFITReturnOptions.dates(today: app.trainer.currentDay).first) }
                let page = NavigationStack {
                    TrainerPlanPageFrame(title: "MFIT") { MFITAccountSection(app: app) }.environment(app)
                }
                let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
                let window = UIWindow(windowScene: scene)
                window.frame = CGRect(x: 0, y: 0, width: 440, height: 620)
                window.overrideUserInterfaceStyle = style
                window.rootViewController = UIHostingController(rootView: page)
                window.isHidden = false
                window.layoutIfNeeded()
                try await Task.sleep(for: .milliseconds(600))
                let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
                window.isHidden = true
                #expect(image.size.width == 440)
                if let output = Self.output, let data = image.pngData() { try data.write(to: output.appending(path: "mfit-\(name)-\(suffix).png")) }
            }
        }
    }
}
