import Foundation
import Insights
import LoopCore
import Storage
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct TrainerEndWeekScreenTests {
    @Test func tappingTheActionOpensTheProposalAndEndsTheWeek() async throws {
        try Self.enableAccessibility()
        let monday = Day(iso: "2026-11-16")!
        let sunday = monday.adding(days: 6)
        let defaults = try #require(UserDefaults(suiteName: "encerrar-tela-\(UUID().uuidString)"))
        let store = TrainerStore(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"), defaults: defaults)
        try store.save(TrainerEngine.create(
            target: TrainerTarget(
                kind: .race, name: "Meia", date: monday.adding(days: 16 * TrainerConstants.weekdayCount), distanceMeters: 21_097.5, goalSeconds: 5_940
            ),
            structure: [1: .easy, 2: .threshold, 3: .easy, 4: .vo2max, 5: .off, 6: .easy, 7: .long], strength: [], history: TrainerHistory(runs: []),
            today: monday, now: .now, startMeters: 60_000, peakMeters: 80_000
        ))
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(),
            remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil), remoteDefaults: defaults, trainerStore: store,
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false, today: { sunday }
        )
        app.trainer.historyReady = { true }
        await app.trainer.load()
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: TrainerAdjustView(entry: TrainerAdjustEntry()).environment(app))
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        try await Self.tap(TrainerAdjustText.endWeek, in: window)
        try await Self.wait { Self.element(TrainerAdjustText.discard, in: window) != nil }
        #expect(Self.element(TrainerAdjustText.discard, in: window) != nil)
        #expect(app.trainer.plan?.isEndedByHand(week: monday) == false)
        try await Self.tap(TrainerAdjustText.endWeek, in: window)
        try await Self.wait { app.trainer.plan?.isEndedByHand(week: monday) == true }
        #expect(app.trainer.plan?.isEndedByHand(week: monday) == true)
    }

    private static func enableAccessibility() throws {
        let library = try #require(dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW))
        let symbol = try #require(dlsym(library, "_AXSSetAutomationEnabled"))
        unsafeBitCast(symbol, to: (@convention(c) (Int32) -> Void).self)(1)
    }

    private static func tap(_ label: String, in window: UIWindow) async throws {
        try await wait { element(label, in: window) != nil }
        #expect(try #require(element(label, in: window), "\(labels(in: window))").accessibilityActivate())
    }

    private static func wait(until condition: () -> Bool) async throws {
        for _ in 0..<50 where !condition() { try await Task.sleep(for: .milliseconds(100)) }
    }

    private static func labels(in root: NSObject) -> [String] {
        [root.accessibilityLabel].compactMap { $0 } + children(of: root).flatMap(labels)
    }

    private static func children(of root: NSObject) -> [NSObject] {
        let count = root.accessibilityElementCount()
        let nodes = count == NSNotFound ? [] : (0..<count).compactMap { root.accessibilityElement(at: $0) as? NSObject }
        return nodes.isEmpty ? (root as? UIView)?.subviews ?? [] : nodes
    }

    private static func element(_ label: String, in root: NSObject) -> NSObject? {
        if root.accessibilityLabel?.hasPrefix(label) == true, root.accessibilityTraits.contains(.button) { return root }
        return children(of: root).lazy.compactMap { element(label, in: $0) }.first
    }
}
