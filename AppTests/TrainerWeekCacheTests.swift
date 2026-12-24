import Foundation
import Insights
import Storage
import Testing
import LoopCore
@testable import loop

private final class WeekCacheClock: @unchecked Sendable {
    var day: Day

    init(_ day: Day) {
        self.day = day
    }
}

@MainActor
@Suite struct TrainerWeekCacheTests {
    private static let monday = Day.today().isoWeekStart.adding(days: TrainerConstants.weekdayCount)

    private static let target = TrainerTarget(
        kind: .race, name: "Meia", date: monday.adding(days: 16 * TrainerConstants.weekdayCount), distanceMeters: 21_097.5, goalSeconds: 5_940
    )

    private static func makeModel(clock: WeekCacheClock) throws -> (TrainerModel, ClaudeStrengthStore) {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let defaults = UserDefaults(suiteName: "week-cache-" + UUID().uuidString)!
        let planStore = StrengthPlanStore(
            url: folder.appending(path: "plan.json"),
            stamps: SyncDocumentStamp(defaults: defaults, syncedKey: StrengthPlanStoreConstants.syncedStampKey, documentKey: StrengthPlanStoreConstants.documentStampKey)
        )
        let claude = ClaudeStrengthStore(defaults: UserDefaults(suiteName: "week-cache-claude-" + UUID().uuidString)!)
        let model = TrainerModel(
            container: try TrainingSchema.container(inMemory: true),
            store: TrainerStore(url: folder.appending(path: "trainer.json"), defaults: defaults),
            today: { clock.day }, defaults: defaults, strengthPlanStore: planStore, claudeStore: claude
        )
        return (model, claude)
    }

    private static func createPlan(_ model: TrainerModel) async {
        await model.createPlan(target: target, structure: TrainerEngine.defaultStructure, strength: [], startMeters: 60_000, peakMeters: 80_000)
    }

    private static func currentRows(_ model: TrainerModel) -> [TrainerDayRow] {
        model.weekGroups.first { $0.isCurrent }?.rows ?? []
    }

    @Test func reorderShowsUpInTheWeek() async throws {
        let clock = WeekCacheClock(Self.monday)
        let (model, _) = try Self.makeModel(clock: clock)
        await Self.createPlan(model)
        let long = try #require(Self.currentRows(model).first { $0.workout.kind == .long })
        let target = long.workout.day.adding(days: 1)
        #expect(model.row(for: target.iso)?.workout.kind != .long)

        var draft = try #require(model.reorderDraft())
        draft.place(.planned(long.workout.day), on: target)
        await model.saveReorder(draft)

        #expect(model.row(for: target.iso)?.workout.kind == .long)
        #expect(Self.currentRows(model).first { $0.workout.day == target }?.workout.kind == .long)
        #expect(model.weekLayout.focus?.rows.first { $0.workout.day == target }?.workout.kind == .long)
    }

    @Test func currentWeekStaysInFocusUntilTheNextStarts() async throws {
        let clock = WeekCacheClock(Self.monday)
        let (model, _) = try Self.makeModel(clock: clock)
        await Self.createPlan(model)
        let long = try #require(Self.currentRows(model).first { $0.workout.kind == .long })
        clock.day = long.workout.day.adding(days: 1)

        #expect(model.weekLayout.focus?.start == Self.monday.weekStart)
        #expect(model.postponableLong(on: long.workout.day) == TrainerLongPostpone(from: long.workout.day, to: clock.day))

        clock.day = clock.day.adding(days: 1)

        #expect(model.weekLayout.focus?.start == clock.day.weekStart)
    }

    @Test func workoutEditShowsUpInTheWeek() async throws {
        let clock = WeekCacheClock(Self.monday)
        let (model, _) = try Self.makeModel(clock: clock)
        await Self.createPlan(model)
        let easy = try #require(Self.currentRows(model).first { $0.workout.kind == .easy && $0.workout.day > Self.monday })
        var edited = easy.workout
        edited.totalMeters += 2_000

        model.saveWorkoutEdit(day: easy.workout.day, edited: edited, swapWith: nil)

        #expect(model.row(for: easy.id)?.workout.totalMeters == easy.workout.totalMeters + 2_000)
        #expect(Self.currentRows(model).first { $0.id == easy.id }?.workout.totalMeters == easy.workout.totalMeters + 2_000)
    }

    @Test func dayChangeMovesTheCurrentWeek() async throws {
        let clock = WeekCacheClock(Self.monday)
        let (model, _) = try Self.makeModel(clock: clock)
        await Self.createPlan(model)
        #expect(model.weekGroups.first { $0.isCurrent }?.start == Self.monday.weekStart)
        #expect(model.row(for: Self.monday.iso)?.status == .today)

        clock.day = Self.monday.adding(days: TrainerConstants.weekdayCount)

        #expect(model.weekGroups.first { $0.isCurrent }?.start == clock.day.weekStart)
        #expect(model.row(for: Self.monday.iso)?.status != .today)
    }

    @Test func strengthPlanAndClaudeWorkoutShowUpInTheRow() async throws {
        let clock = WeekCacheClock(Self.monday)
        let (model, claude) = try Self.makeModel(clock: clock)
        await Self.createPlan(model)
        let tuesday = Self.monday.adding(days: 1)
        #expect(model.row(for: tuesday.iso)?.strength.isEmpty == true)

        let session = TrainerStrengthSession(weekday: 2, group: .upper, legLoad: .light, name: "S", source: .trainer)
        await model.saveStrengthPlan(StrengthPlan(objective: .strength, sessions: [session], start: Self.monday, validity: .weeks(4), builder: .claude))
        #expect(model.row(for: tuesday.iso)?.strength.map(\.source) == [.trainer])
        #expect(model.row(for: tuesday.iso)?.strength.first?.isClaude == false)

        let wednesday = Self.monday.adding(days: 2)
        let workout = GeneratedStrengthWorkout(weekday: 3, group: .core, intensity: .light, minutes: 20, place: .home, exercises: [], adjustments: [])
        var result = ClaudeDayResult(rawDay: wednesday.iso, day: wednesday, why: "porque", workout: workout, errors: [], warnings: [])
        result.replacesMFIT = true
        claude.apply([result], summary: nil, planId: nil)

        #expect(model.row(for: wednesday.iso)?.strength.first?.isClaude == true)
    }
}
