import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI
import Testing
@testable import loop

@MainActor @Suite(.serialized) struct TrainerCycleRaceScreenTests {
    private nonisolated static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0) }
    private static let start = Day(iso: "2026-12-28")!

    private static func plan(continuous: Bool = true) -> TrainerPlan {
        let days = TrainerDayPreference(runs: 6, optional: false, offDays: [5], longDay: 6)
        let cycle = TrainerCycleSettings(
            focus: .performance, referenceMeters: 10_000, weeks: 12, continuous: continuous, increaseMeters: 5_000, maximumPeakMeters: 95_000
        )
        return TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Performance", cycle: cycle), structure: TrainerEngine.suggestedStructure(days), strength: [],
            history: TrainerHistory(runs: []), today: start, now: .now, startMeters: 72_000, peakMeters: 85_000, dayPreference: days,
            paceOverrides: [.easy: 300, .long: 300, .threshold: 250], start: start
        )
    }

    private static func app(today: Day) throws -> AppModel {
        let container = try TrainingSchema.container(inMemory: true)
        container.mainContext.insert(RaceRecord(name: "Outra", day: "2027-04-01", distance: 5_000, goalSeconds: nil, priority: .c))
        container.mainContext.insert(RaceRecord(name: "Alvo", day: "2027-04-04", distance: 15_000, goalSeconds: 3_600, priority: .a))
        try container.mainContext.save()
        let app = try AppModel(
            container: container, keyStore: MemoryKeyStore(), transport: FakeSyncServer(), remoteKeyStore: MemoryKeyStore(nil),
            watchTokenStore: MemoryKeyStore(nil), remoteDefaults: UserDefaults(suiteName: "TrainerCycleRaceScreenTests.\(UUID().uuidString)")!,
            trainerStore: TrainerStore(
                url: FileManager.default.temporaryDirectory.appending(path: "cycle-race-\(UUID().uuidString).json"),
                defaults: UserDefaults(suiteName: "cycle-race-\(UUID().uuidString)")!
            ),
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false, today: { today }
        )
        app.trainer.persist(plan())
        return app
    }

    private static func capture(_ view: some View, app: AppModel, size: CGSize, name: String) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.overrideUserInterfaceStyle = size.width > 500 ? .light : .dark
        let host = UIHostingController(rootView: view.environment(app).modelContainer(app.container))
        host.traitOverrides.horizontalSizeClass = size.width > 500 ? .regular : .compact
        window.rootViewController = host
        window.makeKeyAndVisible()
        try await Task.sleep(for: .seconds(3))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            window.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
        }
        try image.pngData()?.write(to: #require(output).appending(path: "\(name).png"))
        window.isHidden = true
    }

    @Test(arguments: [("longe", "2026-12-28", true), ("aviso", "2027-03-15", true), ("semana-da-prova", "2027-03-30", true), ("sem-prova", "2026-12-28", false)])
    func card(name: String, today: String, hasRace: Bool) throws {
        let today = Day(iso: today)!
        let plan = Self.plan()
        let race = TrainerRaceOption(id: UUID(), name: "Alvo", day: Day(iso: "2027-04-04")!, distance: 15_000, goalSeconds: nil)
        for scheme in [ColorScheme.light, .dark] {
            let card = TrainerCycleCard(plan: plan, cells: [], week: plan.week(covering: today), today: today, race: hasRace ? race : nil)
            let renderer = ImageRenderer(content: card.padding(16).frame(width: 440).background(BrandColors.background).environment(\.colorScheme, scheme))
            let image = try #require(renderer.uiImage)
            #expect(image.size.width == 440)
            if let output = Self.output { try image.pngData()?.write(to: output.appending(path: "ciclo-\(name)-\(scheme == .dark ? "escuro" : "claro").png")) }
        }
    }

    @Test(.enabled(if: output != nil), arguments: ["2026-12-28", "2027-03-15"])
    func plan(today: String) async throws {
        let app = try Self.app(today: Day(iso: today)!)
        for (device, width, height) in [("iphone", 440.0, 1_700.0), ("ipad-vertical", 1_032, 1_376), ("ipad-horizontal", 1_376, 1_300)] {
            let view = NavigationStack { TrainerView(splitWidth: width > 500 ? width : nil) }
            try await Self.capture(view, app: app, size: CGSize(width: width, height: height), name: "tela-plano-\(today)-\(device)")
        }
    }

    @Test(.enabled(if: output != nil)) func shortcutOpensTheFormOnTheRace() async throws {
        let app = try Self.app(today: Day(iso: "2027-03-15")!)
        let race = try #require(try app.container.mainContext.fetch(FetchDescriptor<RaceRecord>()).first { $0.name == "Alvo" })
        try await Self.capture(TrainerNewPlanView(initialRaceId: race.id), app: app, size: CGSize(width: 440, height: 1_300), name: "tela-formulario")
    }
}
