import Foundation
import Insights
import LoopCore
import Storage
import SwiftUI
import Testing
@testable import loop

@MainActor
@Suite struct TrainerDoneSwapAppTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let monday = Day(year: 2026, month: 12, day: 21)

    private static func day(_ offset: Int) -> Day { monday.adding(days: offset) }

    private static func workout(_ offset: Int, _ kind: TrainerDayKind, _ title: String, _ kilometers: Double) -> TrainerWorkout {
        TrainerWorkout(day: day(offset), kind: kind, title: title, totalMeters: kilometers * 1_000, steps: [], rationale: "")
    }

    private static func plan(meters: Double? = 15_000) -> TrainerPlan {
        TrainerPlan(
            target: TrainerTarget(kind: .race, name: "Prova", date: day(100), distanceMeters: meters, goalSeconds: 3_600),
            structure: TrainerEngine.defaultStructure, paces: TrainerPaces(easy: 300, long: 300, threshold: 240, vo2max: 225),
            weeks: [TrainerWeek(index: 1, start: monday, phase: .base, isRecovery: false, plannedMeters: 72_000, longMeters: 20_000, thresholdFocus: "", vo2Focus: "")],
            workouts: [
                workout(0, .easy, "Rodagem 11 km", 11), workout(1, .threshold, "Limiar 12 km", 12), workout(2, .easy, "Rodagem 10 km", 10),
                workout(3, .vo2max, "VO2 máx 10 km", 10), workout(4, .easy, "Rodagem 10 km", 10), workout(5, .long, "Longão 20 km", 20),
                workout(6, .easy, "Rodagem 10 km", 10),
            ],
            versions: []
        )
    }

    private static func model(_ plan: TrainerPlan, defaults: UserDefaults, today: Int = 3) async throws -> TrainerModel {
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

    private static let runs = [0, 3].map { offset in
        TrainerRun(activityId: Int64(offset + 1), day: day(offset), meters: 10_000, seconds: 3_000, kind: .easy)
    }

    private static func draft(_ plan: TrainerPlan, today: Int = 3) throws -> TrainerReorderDraft {
        try #require(TrainerEngine.reorderDraft(plan, strength: nil, today: day(today), doneDays: Set(runs.map(\.day)), strengthDoneDays: [], allowsNoDays: true))
    }

    private static func swap(_ plan: TrainerPlan, choice: TrainerDoneChoice? = nil) throws -> (TrainerDoneSwap, TrainerReorderDraft) {
        let draft = try draft(plan)
        let history = TrainerHistory(runs: runs)
        let swap = choice.map { TrainerEngine.doneSwap(plan, draft: draft, on: day(3), choice: $0, history: history, today: day(3)) }
            ?? TrainerEngine.detectedDoneSwap(plan, draft: draft, history: history, today: day(3))
        return (try #require(swap), draft)
    }

    private static func write(_ view: some View, name: String) throws {
        for (suffix, scheme, width) in [("iphone-escuro", ColorScheme.dark, 430.0), ("iphone-claro", .light, 390.0)] {
            let renderer = ImageRenderer(content: view.padding(16).frame(width: width).background(BrandColors.background).environment(\.colorScheme, scheme))
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            guard let output else { continue }
            try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
            try image.pngData()?.write(to: output.appending(path: "\(name)-\(suffix).png"))
        }
    }

    @Test func cardReadsAsInTheApprovedMock() throws {
        let (swap, initial) = try Self.swap(Self.plan())

        #expect(TrainerDoneSwapText.title(swap) == "Você fez a rodagem de sexta.")
        #expect(TrainerDoneSwapText.body(swap, today: Self.day(3)) == "O VO2 máx de hoje ainda dá para fazer amanhã. "
            + "O longão vai para domingo, para não ficar colado em outro treino forte.")
        let rows = TrainerDoneSwapText.rows(swap, initial: initial)
        #expect(rows.map(\.day) == [3, 4, 5, 6].map(Self.day))
        #expect(rows.map(\.after) == ["Rodagem", "VO2 máx", "Rodagem", "Longão"])
        #expect(rows.map(\.tag) == [TrainerDoneSwapText.done, nil, nil, nil])
        try Self.write(TrainerDoneSwapCard(swap: swap, initial: initial, today: Self.day(3), onOpen: {}, onOther: {}, onKeep: {}), name: "trocado-card")
        try Self.write(TrainerDonePickerList(draft: initial, choice: .constant(swap.choice)), name: "trocado-lista")
    }

    @Test func reorderScreenShowsWhatWasDone() throws {
        let (swap, _) = try Self.swap(Self.plan())
        let (extra, _) = try Self.swap(Self.plan(), choice: .extra)

        #expect(TrainerReorderChange.fixed(Self.day(3), draft: swap.draft, planned: nil, done: true).title == "Rodagem 10 km")
        #expect(TrainerReorderChange.fixed(Self.day(3), draft: extra.draft, planned: nil, done: true).title == TrainerDoneSwapText.extraRun)
    }

    @Test func applyingSavesTheWeekAndHidesTheCard() async throws {
        let defaults = try #require(UserDefaults(suiteName: "trocado-" + UUID().uuidString))
        let model = try await Self.model(Self.plan(), defaults: defaults)
        let (swap, _) = try Self.swap(Self.plan())

        await model.saveReorder(swap.draft)

        #expect(model.plan?.workouts.map(\.kind) == [.easy, .threshold, .easy, .easy, .vo2max, .easy, .long])
        #expect(model.plan?.replacedDays == [Self.day(3)])
        #expect(model.keptDoneSwapDays == [Self.day(3)])
        #expect(model.keptMissedDays.isEmpty)
        #expect(try await Self.model(Self.plan(), defaults: defaults).keptDoneSwapDays == [Self.day(3)])
    }

    @Test func startsHaveDistinctIdentities() {
        let start = TrainerReorderStart.done(TrainerDoneChoiceStart(day: Self.day(3), choice: .extra))

        #expect(start.isDone)
        #expect(TrainerWeekSuggestion.reorder(start).id != TrainerWeekSuggestion.pickDone(Self.day(3)).id)
    }
}
