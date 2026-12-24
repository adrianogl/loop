import Foundation
import Insights
import LoopCore
import Storage
import Testing
@testable import loop

@MainActor
@Suite struct TrainerMissedCardTests {
    private static let monday = Day(year: 2026, month: 12, day: 21)

    private static func day(_ offset: Int) -> Day { monday.adding(days: offset) }

    private static func workout(_ offset: Int, _ kind: TrainerDayKind, _ title: String, _ kilometers: Double) -> TrainerWorkout {
        TrainerWorkout(day: day(offset), kind: kind, title: title, totalMeters: kilometers * 1_000, steps: [], rationale: "")
    }

    static func plan(meters: Double? = 15_000) -> TrainerPlan {
        TrainerPlan(
            target: TrainerTarget(kind: .race, name: "Prova", date: day(100), distanceMeters: meters, goalSeconds: 3_600),
            structure: TrainerEngine.defaultStructure, paces: TrainerPaces(easy: 300, long: 300, threshold: 240, vo2max: 225),
            weeks: [TrainerWeek(index: 1, start: monday, phase: .base, isRecovery: false, plannedMeters: 72_000, longMeters: 20_000, thresholdFocus: "", vo2Focus: "")],
            workouts: [
                workout(0, .easy, "Rodagem 11 km", 11), workout(1, .threshold, "Limiar 12 km", 12), workout(2, .easy, "Rodagem 10 km", 10),
                workout(3, .vo2max, "VO2 máx 10 km", 10), workout(4, .easy, "Rodagem 10 km", 10), workout(5, .long, "Longão 20 km", 20),
                TrainerWorkout(day: day(6), kind: .off, title: "Folga", totalMeters: 0, steps: [], rationale: ""),
            ],
            versions: []
        )
    }

    private static func model(_ plan: TrainerPlan, defaults: UserDefaults, today: Int = 2) async throws -> TrainerModel {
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

    private static func suggestion(_ plan: TrainerPlan, today: Int = 2) throws -> TrainerMissedSuggestion {
        let draft = try #require(TrainerEngine.reorderDraft(plan, strength: nil, today: day(today), doneDays: [day(0)], strengthDoneDays: []))
        return try #require(TrainerEngine.missedSuggestion(plan, draft: draft, history: TrainerHistory(runs: []), today: day(today)))
    }

    @Test func textExplainsTheSwapAndTheReason() throws {
        let suggestion = try Self.suggestion(Self.plan())
        let fit = try #require(suggestion.fit)

        #expect(TrainerMissedText.title(suggestion.missed) == "O limiar de terça não foi feito.")
        #expect(TrainerMissedText.body(suggestion) == "Dá para fazer na quinta, no lugar do VO2 máx. "
            + "O limiar fica porque é o ritmo mais próximo da sua prova de 15 km. O longão continua no sábado.")
        #expect(TrainerMissedText.rows(fit).map(\.changed) == [true, false, false])
        #expect(TrainerMissedText.rows(fit).first?.before == "VO2 máx")
        #expect(TrainerMissedText.rows(fit).first?.after == "Limiar")
    }

    @Test func textWithoutAFitAsksToFollowThePlan() throws {
        let suggestion = try Self.suggestion(Self.plan(meters: 5_000))

        #expect(suggestion.fit == nil)
        #expect(TrainerMissedText.body(suggestion) == TrainerMissedText.noFit)
    }

    @Test func keepingHidesTheCardAndRemembersIt() async throws {
        let defaults = try #require(UserDefaults(suiteName: "missed-" + UUID().uuidString))
        let model = try await Self.model(Self.plan(), defaults: defaults)
        let suggestion = try #require(model.missedSuggestion)

        model.keepMissed(suggestion)

        #expect(model.missedSuggestion == nil)
        #expect(try await Self.model(Self.plan(), defaults: defaults).missedSuggestion == nil)
    }

    @Test func applyingTheSuggestionClosesTheCardAndCanBeRestored() async throws {
        let defaults = try #require(UserDefaults(suiteName: "missed-" + UUID().uuidString))
        let model = try await Self.model(Self.plan(), defaults: defaults)
        let fit = try #require(model.missedSuggestion?.fit)
        let original = try #require(model.plan).workouts
        #expect(model.reorderDraft().flatMap(model.restoredReorder) == nil)

        await model.saveReorder(fit.draft)
        #expect(model.missedSuggestion == nil)

        let draft = try #require(model.reorderDraft())
        #expect(draft.trayWorkouts().map(\.kind).contains(.vo2max))
        let restored = try #require(model.restoredReorder(draft))
        #expect(TrainerReorderChange.changed(Self.day(3), from: draft, to: restored))
        #expect(!TrainerReorderChange.changed(Self.day(5), from: draft, to: restored))
        #expect(TrainerReorderChange.fixed(Self.day(1), draft: restored, planned: nil, done: false).tag == TrainerReorderText.notDone)

        await model.saveReorder(restored)
        #expect(model.plan?.workouts == original)
        #expect(model.reorderDraft().flatMap(model.restoredReorder) == nil)
    }

    @Test func dragPayloadKeepsWhereTheWorkoutCameFrom() {
        for item in [TrainerReorderItem.workout(.planned(Self.day(1))), .workout(.original(Self.day(1)))] {
            #expect(TrainerReorderItem(payload: item.payload) == item)
        }
    }
}
