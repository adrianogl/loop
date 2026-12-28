import LoopCore
import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor
@Suite(.serialized) struct WeekClosingSnapshotTests {
    private typealias F = WeekClosingFixture
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    @Test func pages() async throws {
        for (name, long) in [("parcial", false), ("completa", true)] {
            let fixture = try await F.make(long: long)
            await fixture.refresh()
            for (device, size) in [("ipad-vertical", CGSize(width: 1_192, height: 2_300)), ("ipad-horizontal", CGSize(width: 1_590, height: 2_100)), ("iphone", CGSize(width: 440, height: 2_700))] {
                try await Self.write(NavigationStack { TrainerWeekPage(iso: F.closed.iso).trainerDestinations() }, app: fixture.app, size: size, name: "pagina-\(name)-\(device)")
            }
            guard !long else { continue }
            try await Self.write(
                NavigationStack { TrainerWeekPage(iso: F.closed.adding(days: -7).iso).trainerDestinations() }, app: fixture.app, size: CGSize(width: 440, height: 2_600),
                name: "pagina-antiga-iphone"
            )
            for (device, size) in [("ipad-vertical", CGSize(width: 1_192, height: 1_590)), ("ipad-horizontal", CGSize(width: 1_590, height: 1_192)), ("ipad-metade", CGSize(width: 795, height: 1_192)), ("iphone", CGSize(width: 440, height: 1_600))] {
                try await Self.write(PlanHost(path: []), app: fixture.app, size: size, name: "fechada-plano-\(device)")
            }
            for (device, size) in [("ipad-vertical", CGSize(width: 1_192, height: 1_590)), ("ipad-horizontal", CGSize(width: 1_590, height: 1_192))] {
                let beside = NavigationStack { TrainerView(splitWidth: size.width, chosen: .constant(.week(F.closed.iso))) }
                try await Self.write(beside, app: fixture.app, size: size, name: "fechada-ao-lado-\(device)")
            }
        }
    }

    @Test func sendStatus() async throws {
        #expect(WeekClosingText.status(.none) == nil)
        #expect(WeekClosingText.status(.sending)?.isPending == false)
        #expect(WeekClosingText.status(.sendingWorkouts) == WeekClosingStatus(text: "Enviando os treinos ao relógio.", isPending: false))
        #expect(WeekClosingText.status(.watchPending) == WeekClosingStatus(text: "Falta enviar a semana nova ao relógio.", isPending: true))
        #expect(WeekClosingText.status(.emailPending) == WeekClosingStatus(text: "Falta enviar o e-mail da semana.", isPending: true))
        let fixture = try await F.make(long: false)
        await fixture.refresh()
        for (name, state) in [("enviando", ClosedWeekSendState.sending), ("falta-relogio", .watchPending)] {
            fixture.app.closedWeekSend = state
            for (device, size) in [("ipad-horizontal", CGSize(width: 1_590, height: 1_192)), ("iphone", CGSize(width: 440, height: 956))] {
                try await Self.write(PlanHost(path: []), app: fixture.app, size: size, name: "status-\(name)-\(device)")
            }
        }
    }

    private static func write(_ view: some View, app: AppModel, size: CGSize, name: String) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        for (suffix, style) in [("claro", UIUserInterfaceStyle.light), ("escuro", .dark)] {
            let host = UIHostingController(rootView: view.environment(app).modelContainer(app.trainer.container))
            host.traitOverrides.horizontalSizeClass = size.width > 700 ? .regular : .compact
            let window = UIWindow(windowScene: scene)
            window.frame = CGRect(origin: .zero, size: size)
            window.overrideUserInterfaceStyle = style
            window.rootViewController = host
            window.makeKeyAndVisible()
            try await Task.sleep(for: .seconds(2))
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1.5
            let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                host.view.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
            }
            var images = [("\(name)-\(suffix)", image)]
            if name.hasPrefix("pagina-"), let scroll = Self.scroll(in: host.view), scroll.contentSize.height > size.height {
                scroll.contentOffset.y = scroll.contentSize.height - size.height + scroll.adjustedContentInset.bottom
                try await Task.sleep(for: .milliseconds(500))
                images.append(("\(name)-fim-\(suffix)", UIGraphicsImageRenderer(size: size, format: format).image { _ in
                    host.view.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
                }))
            }
            window.isHidden = true
            guard let output else { continue }
            try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
            for (file, image) in images { try image.pngData()?.write(to: output.appending(path: "\(file).png")) }
        }
    }

    private static func scroll(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView { return scroll }
        return view.subviews.lazy.compactMap { Self.scroll(in: $0) }.first
    }
}
