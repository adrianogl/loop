import Foundation
import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor @Suite struct InstallExpirySnapshotTests {
    @Test func rendersTheRowAndThePage() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let eve = model(hours: 24)
        let last = model(hours: 0.5)
        for scheme in [ColorScheme.light, .dark] {
            let rows = VStack(alignment: .leading, spacing: DSSpacing.s4) {
                DSAnswerHeadline(primary: "Rodagem 10 km hoje.", secondary: "Pode treinar forte.", breaksLine: true)
                if let notice = eve.notice { InstallExpiryRow(notice: notice) }
                if let notice = last.notice { InstallExpiryRow(notice: notice) }
                Spacer()
            }
            .padding(BrandConstants.screenPadding)
            .background(BrandBackground())
            try await write(rows, scheme: scheme, height: 420, to: dir, name: "expiry-rows")
            try await write(InstallExpiryView(model: eve), scheme: scheme, height: 560, to: dir, name: "expiry-page")
            try await write(InstallExpiryView(model: model(hours: 24, source: .invite)), scheme: scheme, height: 560, to: dir, name: "expiry-invite")
        }
    }

    private func model(hours: Double, source: InstallSource = .mac) -> InstallExpiryModel {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let expiry = now.addingTimeInterval(hours * 3_600)
        return InstallExpiryModel(expiry: expiry, source: source, device: "iPhone", scheduler: FakeNotificationScheduler(), now: { now }, calendar: calendar)
    }

    private func write(_ view: some View, scheme: ColorScheme, height: CGFloat, to dir: String, name: String) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 440, height: height)
        window.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
        window.rootViewController = UIHostingController(rootView: view)
        window.makeKeyAndVisible()
        try await Task.sleep(for: .milliseconds(800))
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
        try image.pngData()?.write(to: URL(filePath: dir).appending(path: "\(name)-\(scheme == .dark ? "dark" : "light").png"))
        window.isHidden = true
    }
}
