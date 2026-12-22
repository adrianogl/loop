import Foundation
import Insights
import Storage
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
        #expect(model.nextWeekNotice?.index == 2)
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
        #expect(model.visibleWeekIndex == 2)
        #expect(model.closedWeek?.index == 1)
        #expect(model.closedWeek?.start == Self.monday)
        #expect(model.visibleRow(for: next.iso) != nil)
        #expect(model.visibleRow(for: next.adding(days: 7).iso) == nil)
        #expect(model.cycleCells.map(\.id) == [2, 1])
        #expect(model.scoreboards.map(\.weekIndex) == [1])
        #expect(model.nextWeekNotice?.index == 3)
    }

    @Test func mondayShowsItsWeekWithoutPublishing() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        clock.day = Self.monday.adding(days: 7)

        #expect(model.weekLayout.focus?.start == clock.day)
        #expect(model.closedWeek == nil)
        #expect(model.nextWeekNotice?.index == 3)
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

    @Test func releaseTextFollowsTheClosingDay() {
        let sunday = Day(iso: "2026-12-27")!
        let today = Day(iso: "2026-12-22")!
        func text(_ day: Day, isRun: Bool = true, isLong: Bool = true, today: Day) -> String {
            TrainerVisibleWeekText.release(WeeklyPublishAnchor(day: day, isRun: isRun, isLong: isLong, postponed: false), today: today, minutes: 1_200)
        }

        #expect(text(sunday, today: today) == "sai no domingo, depois do longão")
        #expect(text(sunday, isLong: false, today: today) == "sai no domingo, depois do último treino")
        #expect(text(sunday.adding(days: -2), isLong: false, today: today) == "sai na sexta, depois do último treino")
        #expect(text(sunday, isRun: false, isLong: false, today: today) == "sai no domingo, às 20h")
        #expect(text(sunday, today: sunday) == "sai hoje, depois do longão")
        #expect(text(sunday.adding(days: -1), today: sunday) == "sai hoje")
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

    @Test func calendarHasNoLimitAfterTheRace() async throws {
        let clock = VisibleWeekClock(Self.monday)
        let model = try await Self.makeModel(clock: clock)
        #expect(model.calendarLast == Self.monday.adding(days: 6))

        clock.day = Self.monday.adding(days: 16 * 7 + 1)

        #expect(model.hasActivePlan)
        #expect(model.calendarLast == nil)
    }

    @Test func todayDoesNotAnnounceAHiddenTomorrow() {
        let input = TodayAnswerInput(tomorrowHidden: true)

        #expect(TodayAnswerText.tomorrow(input) == "A próxima semana ainda não saiu.")
        #expect(TodayAnswerText.tomorrow(TodayAnswerInput()) == TodayAnswerText.tomorrowNothing)
    }

    @Test func calendarStopsAtTheVisibleWeek() {
        let month = Day(iso: "2026-12-01")!
        let today = Day(iso: "2026-12-22")!
        let last = Day(iso: "2026-12-27")!

        #expect(WorkoutCalendarModel.plannedRange(month: month, today: today, last: last) == today...last)
        #expect(WorkoutCalendarModel.plannedRange(month: Day(iso: "2027-01-01")!, today: today, last: last) == nil)
        #expect(WorkoutCalendarModel.shows(last.adding(days: 1), month: month))
        #expect(!WorkoutCalendarModel.shows(last.adding(days: 1), month: Day(iso: "2027-02-01")!))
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
                DSLaneGroup(title: group.title) {
                    ForEach(group.rows) { row in
                        TrainerWeekLane(data: TrainerWeekBoardText.lane(row, runs: [], today: model.currentDay, difficulty: model.weekDifficulty(group)))
                    }
                }
            }
            DSLaneGroup {
                if let closed = model.closedWeek { TrainerClosedWeekCard(week: closed) } else if let notice = model.nextWeekNotice { TrainerNextWeekCard(notice: notice) }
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
