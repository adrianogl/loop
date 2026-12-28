import Foundation
import Insights
import LoopCore
import Storage
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct TrainerDayChangeTests {
    private static let monday = Day(year: 2026, month: 12, day: 21)

    private static func day(_ offset: Int) -> Day { monday.adding(days: offset) }

    static func model(_ plan: TrainerPlan = TrainerMissedCardTests.plan(), today: Int) async throws -> TrainerModel {
        let defaults = try #require(UserDefaults(suiteName: "dia-" + UUID().uuidString))
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = TrainerStore(url: folder.appending(path: "trainer.json"), defaults: defaults)
        try store.save(plan)
        let model = TrainerModel(
            container: try TrainingSchema.container(inMemory: true), store: store, today: { [now = day(today)] in now }, defaults: defaults,
            strengthPlanStore: StrengthPlanStore(
                url: folder.appending(path: "plan.json"),
                stamps: SyncDocumentStamp(defaults: defaults, syncedKey: StrengthPlanStoreConstants.syncedStampKey, documentKey: StrengthPlanStoreConstants.documentStampKey)
            ),
            claudeStore: ClaudeStrengthStore(defaults: defaults)
        )
        await model.load()
        return model
    }

    private static func target(_ model: TrainerModel, from: Int, to: Int) throws -> TrainerDayChangeTarget {
        try #require(model.dayChangeTargets(from: day(from)).first { $0.day == day(to) })
    }

    @Test(arguments: 0..<7, [WeekStart.monday, .sunday]) func everyPreviousWayToChangeTheDayIsStillThere(today: Int, start: WeekStart) async throws {
        try await WeekStart.$scoped.withValue(start) { try await Self.checkEveryWay(today: today) }
    }

    private static func checkEveryWay(today: Int) async throws {
        let model = try await model(today: today)
        let selectable = Set(model.adjustDayCells().filter(\.isSelectable).map(\.day))
        #expect(selectable.isSuperset(of: model.adjustableDays()))
        for offset in 0..<7 {
            let origin = Self.day(offset)
            let targets = Set(model.dayChangeTargets(from: origin).map(\.day))
            let free = model.moveTargets(from: origin).filter(\.available).map(\.day)
            let swaps = model.adjustableDays().contains(origin) ? model.swapCandidates(for: origin) : []
            let long = [model.postponableLong(on: origin)?.to].compactMap { $0 }
            #expect(targets.isSuperset(of: free + swaps + long))
            if !(free + swaps + long).isEmpty, model.isVisible(origin) { #expect(selectable.contains(origin)) }
            for target in model.dayChangeTargets(from: origin) {
                #expect(model.dayChangeProposal(from: origin, to: target) != nil)
            }
        }
    }

    @Test func freeDayReceivesTheWorkoutAndCanGoBack() async throws {
        let model = try await Self.model(today: 2)
        let original = try #require(model.plan).workouts
        let free = try Self.target(model, from: 4, to: 6)
        #expect(free.kind == .move)
        #expect(free.label == "Dom 27 · livre")

        await model.apply(try #require(model.dayChangeProposal(from: Self.day(4), to: free)))
        #expect(model.plan?.workouts[6].kind == .optionalEasy)

        let back = try Self.target(model, from: 6, to: 4)
        #expect(back.kind.goesBack)
        #expect(back.label == "Voltar para sexta")
        await model.apply(try #require(model.dayChangeProposal(from: Self.day(6), to: back)))
        #expect(model.plan?.workouts.map(\.kind) == original.map(\.kind))
        #expect(model.plan?.movedWorkouts.isEmpty == true)
    }

    @Test func busyDaySwaps() async throws {
        let model = try await Self.model(today: 2)
        let busy = try Self.target(model, from: 4, to: 3)
        #expect(busy.kind == .swap)
        #expect(busy.label == "Qui 24 · troca com Subidas")

        await model.apply(try #require(model.dayChangeProposal(from: Self.day(4), to: busy)))
        #expect(model.plan?.workouts[3].kind == .optionalEasy)
        #expect(model.plan?.workouts[4].kind == .vo2max)
    }

    @Test func longRunKeepsThePostponeRuleAndGoesBack() async throws {
        let model = try await Self.model(today: 2)
        let next = try Self.target(model, from: 5, to: 6)
        #expect(next.kind == .postponeLong)

        await model.apply(try #require(model.dayChangeProposal(from: Self.day(5), to: next)))
        #expect(model.plan?.postponedLongs == [Self.day(5)])

        let back = try Self.target(model, from: 6, to: 5)
        #expect(back.kind == .restoreLong)
        await model.apply(try #require(model.dayChangeProposal(from: Self.day(6), to: back)))
        #expect(model.plan?.postponedLongs.isEmpty == true)
        #expect(model.plan?.workouts[5].kind == .long)
    }

    @Test func yesterdaysLongRunCanStillGoToSunday() async throws {
        let model = try await Self.model(today: 6)

        #expect(try Self.target(model, from: 5, to: 6).kind == .postponeLong)
        #expect(model.adjustDayCells()[5].isSelectable)
        #expect(!model.adjustDayCells()[5].isEditable)
    }

    @Test func missedWorkoutTakesTheDayOfAnother() async throws {
        let model = try await Self.model(today: 2)
        #expect(model.adjustDayCells()[1].isMissed)
        let busy = try Self.target(model, from: 1, to: 3)
        #expect(busy.kind == .placeMissed)
        #expect(busy.label == "Qui 24 · no lugar de Subidas")
        #expect(try Self.target(model, from: 1, to: 6).kind == .move)

        let proposal = try #require(model.dayChangeProposal(from: Self.day(1), to: busy))
        #expect(proposal.summary == "Limiar de terça passa para quinta. Subidas de quinta saem da semana e ficam em Reorganizar, se quiser voltar.")
        await model.apply(proposal)
        #expect(model.plan?.workouts.map(\.kind) == [.easy, .off, .easy, .threshold, .optionalEasy, .long, .off])
        #expect(model.keptMissedDays.isEmpty)
        #expect(model.reorderDraft()?.trayWorkouts().map(\.kind).contains(.vo2max) == true)
    }

    @Test func weekStartingOnSundayStillOffersTheNextSunday() async throws {
        try await WeekStart.$scoped.withValue(.sunday) {
            let model = try await Self.model(today: 2)
            #expect(try Self.target(model, from: 5, to: 6).kind == .postponeLong)
            #expect(try Self.target(model, from: 4, to: 6).kind == .move)
        }
    }

    @Test func removedRunKeepsItsOwnDistance() async throws {
        let model = try await Self.model(today: 2)
        let missed = try #require(model.plan).workouts[0]
        let replaced = try #require(model.plan).workouts[2]
        try #require(missed.kind == replaced.kind && missed.totalMeters != replaced.totalMeters)
        await model.apply(try #require(model.dayChangeProposal(from: Self.day(0), to: Self.target(model, from: 0, to: 2))))

        #expect(model.plan?.workouts[2].totalMeters == missed.totalMeters)
        let tray = try #require(model.reorderDraft()).trayWorkouts().filter { $0.kind == .easy }
        #expect(tray.map(\.totalMeters) == [replaced.totalMeters])
    }

    @Test func replacingADayKeepsTheOtherPostponements() async throws {
        let model = try await Self.model(today: 2)
        await model.apply(try #require(model.dayChangeProposal(from: Self.day(4), to: Self.target(model, from: 4, to: 6))))
        await model.apply(try #require(model.dayChangeProposal(from: Self.day(1), to: Self.target(model, from: 1, to: 3))))

        #expect(model.plan?.workouts[3].kind == .threshold)
        #expect(try Self.target(model, from: 6, to: 4).kind.goesBack)
    }

    @Test func actionsFollowTheChosenDay() async throws {
        let model = try await Self.model(today: 2)
        let cells = model.adjustDayCells()
        for (offset, name) in [(1, "nao-feito"), (4, "rodagem")] {
            let targets = model.dayChangeTargets(from: Self.day(offset))
            let view = VStack(alignment: .leading, spacing: DSSpacing.s4) {
                TrainerAdjustDayStrip(cells: cells, selected: .constant(Self.day(offset)))
                TrainerAdjustActionGroups(selected: .changeDay, day: cells[offset], isLightWeek: false, endWeekHint: nil, onSelect: { _ in }) {
                    DSFlowLayout(spacing: DSSpacing.s2) {
                        ForEach(targets) { DSFilterChip(title: $0.label, isSelected: false) {} }
                    }
                }
            }
            try TrainerDaysVolumeSnapshotTests.save(view, name: "semana-\(name)")
        }
    }

    @Test func wholeScreensForTheMockComparison() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let defaults = try #require(UserDefaults(suiteName: "dia-telas-\(UUID().uuidString)"))
        let store = TrainerStore(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"), defaults: defaults)
        try store.save(TrainerMissedCardTests.plan())
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(),
            remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil),
            remoteDefaults: defaults, trainerStore: store, remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false
        )
        await app.trainer.load()
        try await Self.render(TrainerAdjustView(entry: TrainerAdjustEntry()).environment(app), name: "tela-ajustar", dir: dir)
        try await Self.render(TrainerAdjustView(entry: TrainerAdjustEntry(day: Self.day(1), chip: .changeDay)).environment(app), name: "tela-mudar-dia", dir: dir)
        try await Self.render(NavigationStack { TrainerPlanSettingsPage() }.environment(app), name: "tela-configurar", dir: dir)
        try await Self.render(NavigationStack { TrainerHistoryPage() }.environment(app), name: "tela-historico", dir: dir)
        let tablet = CGSize(width: 1_024, height: 1_366)
        try await Self.render(TrainerAdjustView(entry: TrainerAdjustEntry(day: Self.day(1), chip: .changeDay)).environment(app), name: "ipad-mudar-dia", dir: dir, size: tablet)
        try await Self.render(NavigationStack { TrainerPlanSettingsPage() }.environment(app), name: "ipad-configurar", dir: dir, size: tablet)
    }

    private static func render(_ view: some View, name: String, dir: String, size: CGSize = CGSize(width: 402, height: 874)) async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        for (style, suffix) in [(UIUserInterfaceStyle.dark, "escuro"), (.light, "claro")] {
            let window = UIWindow(windowScene: scene)
            window.frame = CGRect(origin: .zero, size: size)
            window.overrideUserInterfaceStyle = style
            window.rootViewController = UIHostingController(rootView: view)
            window.makeKeyAndVisible()
            try await Task.sleep(for: .milliseconds(700))
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
            try image.pngData()?.write(to: URL(filePath: dir).appending(path: "\(name)-\(suffix).png"))
            window.isHidden = true
        }
    }
}
