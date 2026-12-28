import Foundation
import Insights
import Storage
import SwiftData
import SwiftUI
import Testing
import LoopCore
@testable import loop

private final class VisibleWeekClock: @unchecked Sendable {
    var day: Day

    init(_ day: Day) {
        self.day = day
    }
}

@MainActor
@Suite struct TrainerVisibleWeekTests {
    private static let monday = Day.today().isoWeekStart.adding(days: 7)
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static func makeModel(clock: VisibleWeekClock) async throws -> TrainerModel {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let defaults = UserDefaults(suiteName: "visible-week-" + UUID().uuidString)!
        let model = TrainerModel(
            container: try TrainingSchema.container(inMemory: true),
            store: TrainerStore(url: folder.appending(path: "trainer.json"), defaults: defaults),
            today: { clock.day }, defaults: defaults,
            strengthPlanStore: StrengthPlanStore(
                url: folder.appending(path: "plan.json"),
                stamps: SyncDocumentStamp(defaults: defaults, syncedKey: StrengthPlanStoreConstants.syncedStampKey, documentKey: StrengthPlanStoreConstants.documentStampKey)
            ),
            claudeStore: ClaudeStrengthStore(defaults: defaults)
        )
        let target = TrainerTarget(kind: .race, name: "Meia", date: monday.adding(days: 16 * 7), distanceMeters: 21_097.5, goalSeconds: 5_940)
        await model.createPlan(target: target, structure: TrainerEngine.defaultStructure, strength: [], startMeters: 60_000, peakMeters: 80_000)
        return model
    }

    @Test func missedWorkoutLeftOutOfTheReorganizedWeekStaysOnItsDayAndInTheVolume() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        let created = try #require(model.plan)
        let week = created.workouts.filter { $0.day.isoWeekStart == Self.monday }
        let missed = try #require(week.first { $0.kind == .threshold })
        let next = try #require(week.first { $0.kind == .vo2max && $0.day > missed.day })
        let planned = week.reduce(0) { $0 + $1.totalMeters }
        clock.day = missed.day.adding(days: 1)
        let noon = clock.day.chartDate.addingTimeInterval(43_200)

        var first = try #require(model.reorderDraft())
        first.place(.planned(missed.day), on: next.day)
        model.persist(TrainerEngine.reorderWeek(created, draft: first, now: noon))
        var second = try #require(model.reorderDraft())
        second.place(.original(next.day), on: next.day)
        model.persist(TrainerEngine.reorderWeek(try #require(model.plan), draft: second, now: noon))

        let group = try #require(model.weekGroups.first { $0.start == Self.monday })
        let row = try #require(group.rows.first { $0.workout.day == missed.day })
        #expect(model.plan?.workouts.first { $0.day == missed.day }?.kind == .off)
        #expect(row.workout.kind == .threshold)
        #expect(row.status == .missed)
        #expect(TrainerWeekBoardText.detail(row, runs: [])?.text == TrainerText.missedStatus)
        #expect(abs((group.plannedKilometers ?? 0) * 1_000 - planned) < 1)
        #expect(abs((SidebarWeekText.summary(model)?.plannedMeters ?? 0) - planned) < 1)
        #expect(model.activeWorkouts.first { $0.day == missed.day }?.kind == .threshold)
        #expect(!model.adjustableDays().contains(missed.day))
    }

    private static func publish(_ week: Day, _ model: TrainerModel) {
        WeeklyPublishStore(defaults: model.defaults).markPublished(week)
        model.reloadPublishedWeek()
    }

    @Test func onlyTheCurrentWeekShowsBeforeClosing() async throws {
        let model = try await Self.makeModel(clock: VisibleWeekClock(Self.monday))
        let next = Self.monday.adding(days: 7)

        #expect(model.plan?.workouts.contains { $0.day >= next } == true)
        #expect(model.weekGroups.map(\.start) == [Self.monday])
        #expect(model.weekLayout.upcoming.isEmpty)
        #expect(model.visibleWorkouts.allSatisfy { $0.day < next })
        #expect(model.visibleRow(for: next.iso) == nil)
        #expect(model.isHiddenDay(next.iso))
        #expect(model.adjustableDays().allSatisfy { $0 < next })
        #expect(model.adjustDayCells().allSatisfy { $0.day < next })
        #expect(model.cycleCells.map(\.id) == [1])
        #expect(model.closedWeek == nil)
    }

    @Test func theNextWeekReplacesTheCurrentAfterClosing() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        let next = Self.monday.adding(days: 7)
        clock.day = Self.monday.adding(days: 6)
        #expect(model.weekLayout.focus?.start == Self.monday)

        Self.publish(next, model)

        #expect(model.weekLayout.focus?.start == next)
        #expect(model.visibleWeek?.number == 2)
        #expect(model.closedWeek?.index == 1)
        #expect(model.closedWeek?.start == Self.monday)
        #expect(model.visibleRow(for: next.iso) != nil)
        #expect(model.visibleRow(for: next.adding(days: 7).iso) == nil)
        #expect(model.cycleCells.map(\.id) == [2, 1])
        #expect(model.scoreboards.map(\.weekIndex) == [1])
    }

    @Test func mondayShowsItsWeekWithoutPublishing() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        clock.day = Self.monday.adding(days: 7)

        #expect(model.weekLayout.focus?.start == clock.day)
        #expect(model.closedWeek?.index == 1)
    }

    @Test func aPlanThatStartsNextWeekShowsItsFirstWeek() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        clock.day = Self.monday.adding(days: -3)

        #expect(model.visibleWindow.weekStart == Self.monday)
        #expect(model.visibleRow(for: Self.monday.adding(days: 7).iso) == nil)
    }

    @Test func windowKeepsAWorkoutMovedPastItsEnd() {
        let window = TrainerVisibleWindow(weekStart: Self.monday, last: Self.monday.adding(days: 6), movedDays: [Self.monday.adding(days: 7)])

        #expect(window.contains(Self.monday.adding(days: 7)))
        #expect(!window.contains(Self.monday.adding(days: 8)))
    }

    @Test func closedWeekLineMatchesTheMock() {
        let week = TrainerClosedWeek(index: 6, start: Self.monday, doneMeters: 72_900, plannedMeters: 72_600, doneWorkouts: 6, plannedWorkouts: 6, longClosed: true)

        #expect(TrainerVisibleWeekText.title(week) == "Semana 6 fechada")
        #expect(TrainerVisibleWeekText.detail(week) == "72,9 de 72,6 km · 6 de 6 treinos · ✓ longão")
    }

    @Test func proposalDoesNotListHiddenWorkouts() async throws {
        let model = try await Self.makeModel(clock: VisibleWeekClock(Self.monday))
        let before = try #require(model.plan)
        let next = Self.monday.adding(days: 7)
        var hidden = before
        var mixed = before
        for index in before.workouts.indices where before.workouts[index].kind == .easy {
            mixed.workouts[index].totalMeters += 3_000
            mixed.workouts[index].title += "+"
            if before.workouts[index].day >= next {
                hidden.workouts[index].totalMeters += 3_000
                hidden.workouts[index].title += "+"
            }
        }
        func proposal(_ after: TrainerPlan) -> TrainerAdjustProposal {
            TrainerAdjustRouter.proposal(
                action: .lightWeek(next), before: before, after: after, today: Self.monday, fallback: "ok", isVisible: model.isVisible
            )
        }

        #expect(proposal(hidden).rows.isEmpty)
        #expect(proposal(hidden).summary == TrainerVisibleWeekText.hiddenRequest)
        #expect(!proposal(mixed).rows.isEmpty)
        #expect(proposal(mixed).rows.allSatisfy { $0.day < next })
        #expect(proposal(mixed).hiddenRows == 0)
        #expect(proposal(mixed).note == TrainerVisibleWeekText.hiddenRows)
        #expect(proposal(before).summary == TrainerAdjustText.noChange)
    }

    @Test func historyHidesChangesOfTheNextWeeks() async throws {
        let model = try await Self.makeModel(clock: VisibleWeekClock(Self.monday))
        let version = TrainerVersion(number: 2, createdAt: .now, trigger: .strengthChanged, summary: "", changes: [
            TrainerChange(kind: .changed, day: Self.monday, title: "a", reason: ""),
            TrainerChange(kind: .changed, day: Self.monday.adding(days: 8), title: "b", reason: ""),
            TrainerChange(kind: .skeleton, weekIndex: 5, title: "c", reason: ""),
            TrainerChange(kind: .unchanged, title: "d", reason: ""),
        ])

        #expect(model.visibleChanges(version.changes).map(\.title) == ["a", "d"])
        #expect(model.previewLines(version.changes) == ["a", TrainerVisibleWeekText.hiddenRows])
        #expect(model.previewLines([version.changes[1]]) == [TrainerVisibleWeekText.hiddenRequest])
    }

    @Test func chatAndEmailLeaveTheNextWeekOut() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        let plan = try #require(model.plan)
        clock.day = Self.monday.adding(days: 5)
        let context = TrainerChatContextBuilder.context(plan: plan, history: TrainerHistory(runs: []), today: clock.day, isVisible: model.isVisible)
        #expect(context.blockLines.count == 2)
        #expect(context.facts.contains(TrainerVisibleWeekText.chatRule))
        #expect(TrainerChatActions.detect(question: "Posso trocar terça e quarta?", answer: "", plan: plan, today: clock.day, isVisible: model.isVisible).isEmpty)

        var after = plan
        for index in after.workouts.indices where after.workouts[index].day >= Self.monday.adding(days: 7) { after.workouts[index].totalMeters += 1_000 }
        let email = PlanChangeEmailBuilder.email(
            before: plan.workouts, after: after, versions: [], kind: .adjustPlan, today: clock.day, now: .now, isVisible: model.isVisible
        )
        #expect(email == nil)
    }

    @Test func workoutAnalysisDoesNotRevealTheNextWeek() async throws {
        let defaults = GeminiFixtures.defaults()
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(), remoteKeyStore: MemoryKeyStore(nil),
            watchTokenStore: MemoryKeyStore(nil), geminiKeyStore: MemoryKeyStore(nil), remoteDefaults: defaults,
            trainerStore: TrainerStore(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"), defaults: defaults),
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false
        )
        let target = TrainerTarget(kind: .race, name: "Meia", date: Self.monday.adding(days: 16 * 7), distanceMeters: 21_097.5, goalSeconds: 5_940)
        await app.trainer.createPlan(target: target, structure: TrainerEngine.defaultStructure, strength: [], startMeters: 60_000, peakMeters: 80_000, start: Self.monday)
        let runs = try #require(app.trainer.plan).workouts.filter { $0.kind != .off && $0.kind != .race }
        let visible = try #require(runs.first { app.trainer.isVisible($0.day) })
        let hidden = try #require(runs.first { !app.trainer.isVisible($0.day) })

        #expect(app.narratives.nextWorkout(visible.day.adding(days: -1).iso) != nil)
        #expect(app.narratives.nextWorkout(hidden.day.adding(days: -1).iso) == nil)
    }

    @Test func monthListsPlannedOnlyWithoutAnOngoingCycle() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        #expect(!model.showsPlannedInMonth)

        clock.day = Self.monday.adding(days: 16 * 7 + 1)

        #expect(model.hasActivePlan)
        #expect(model.showsPlannedInMonth)
    }

    @Test func monthShowsOnlyTheReleasedWeekFromTodayOn() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        let next = Self.monday.adding(days: 7)
        #expect(model.plannedMonthRows.isEmpty)
        await model.load()
        let runDays = { model.visibleWorkouts.filter { $0.kind != .off && $0.day >= clock.day }.map(\.day).sorted() }
        #expect(!model.plannedMonthRows.isEmpty)
        #expect(model.plannedMonthRows.map(\.workout.day) == runDays())

        clock.day = Self.monday.adding(days: 3)
        #expect(model.plannedMonthRows.allSatisfy { $0.workout.day >= clock.day && $0.workout.day < next })

        Self.publish(next, model)
        #expect(model.plannedMonthRows.contains { $0.workout.day >= next })
        #expect(model.plannedMonthRows.allSatisfy { $0.workout.day < next.adding(days: 7) })

        clock.day = Self.monday.adding(days: 16 * 7 + 1)
        #expect(model.plannedMonthRows.isEmpty)
    }

    @Test func monthDropsTheRunAlreadyDoneToday() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        await model.load()
        let workout = try #require(model.visibleWorkouts.first { $0.kind != .off })
        clock.day = workout.day
        #expect(model.plannedMonthRows.contains { $0.workout.day == workout.day })

        let context = ModelContext(model.container)
        context.insert(ActivityRecord(
            activityId: 1, typeKey: "running", name: "Corrida", start: TrainerWeekBoard.date(workout.day).addingTimeInterval(25_200),
            distance: workout.totalMeters, duration: workout.totalMeters * 0.3, workoutName: nil
        ))
        try context.save()
        await model.load()

        #expect(!model.plannedMonthRows.contains { $0.workout.day == workout.day && $0.hasPendingRun })
    }

    @Test func todayDoesNotAnnounceAHiddenTomorrow() {
        let input = TodayAnswerInput(tomorrowHidden: true)

        #expect(TodayAnswerText.tomorrow(input) == "A próxima semana ainda não saiu.")
        #expect(TodayAnswerText.tomorrow(TodayAnswerInput()) == TodayAnswerText.tomorrowNothing)
    }

    @Test func planPageSnapshots() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        try Self.write(Self.page(model), name: "semana-antes")
        clock.day = Self.monday.adding(days: 6)
        Self.publish(Self.monday.adding(days: 7), model)
        try Self.write(Self.page(model), name: "semana-depois")
    }

    private static func page(_ model: TrainerModel) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if let group = model.weekLayout.focus {
                TrainerWeekLoadBlock(data: TrainerWeekLoadText.block(difficulty: model.weekDifficulty(group), doneKilometers: 0, plannedKilometers: group.plannedKilometers, showsAverage: true))
                DSLaneGroup {
                    ForEach(group.rows) { row in
                        TrainerWeekLane(data: TrainerWeekBoardText.lane(row, runs: [], today: model.currentDay, difficulty: model.weekDifficulty(group)))
                    }
                }
            }
            DSLaneGroup {
                if let closed = model.closedWeek { WeekClosingLane(week: WeekClosingHeader(start: closed.start, title: TrainerVisibleWeekText.title(closed), detail: TrainerVisibleWeekText.detail(closed), closing: nil)) }
            }
        }
    }

    private static func write(_ view: some View, name: String) throws {
        let content = view.padding(16).frame(width: 390).background(BrandColors.background).environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let image = try #require(renderer.uiImage)
        guard let output else { return }
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        try image.pngData()?.write(to: output.appending(path: "\(name).png"))
    }
}
