import Foundation
import Insights
import LoopCore
import Storage
import SwiftData
import Testing
@testable import loop

private final class CycleClock: @unchecked Sendable {
    var day: Day

    init(_ day: Day) { self.day = day }
}

@MainActor
@Suite struct TrainerCyclePlanModelTests {
    private static let thursday = Day(iso: "2026-11-12")!
    private static let monday = Day(iso: "2026-11-16")!

    private static func makeModel(_ clock: CycleClock) throws -> TrainerModel {
        let store = TrainerStore(
            url: FileManager.default.temporaryDirectory.appending(path: "cycle-plan-\(UUID().uuidString).json"),
            defaults: UserDefaults(suiteName: "cycle-plan-\(UUID().uuidString)")!
        )
        return TrainerModel(
            container: try TrainingSchema.container(inMemory: true), store: store, today: { clock.day },
            defaults: UserDefaults(suiteName: "cycle-plan-model-\(UUID().uuidString)")!, planChangeEmails: .some(nil)
        )
    }

    private static func draft(_ focus: TrainerFocus = .performance, weeks: Int = 12, continuous: Bool = true, start: Day) -> TrainerPlanDraft {
        var form = TrainerCycleForm()
        form.choose(focus)
        form.weeks = weeks
        form.continuous = continuous
        return TrainerPlanDraft(
            target: form.target(peakMeters: 85_000), structure: TrainerEngine.defaultStructure, strength: [], startMeters: 72_000, peakMeters: 85_000,
            lightWeeks: [], longMode: .continuous, dayPreference: .standard, paceOverrides: [.easy: 300, .long: 300, .threshold: 250], start: start
        )
    }

    @Test func futureStartWaitsWhileTheCurrentPlanContinues() async throws {
        let clock = CycleClock(Self.thursday)
        let model = try Self.makeModel(clock)
        await model.confirm(Self.draft(.volume, start: Self.thursday))
        let current = try #require(model.plan)

        await model.confirm(Self.draft(start: Self.monday.adding(days: 7)))

        #expect(model.plan?.next?.start == Self.monday.adding(days: 7))
        #expect(model.plan?.workouts == current.workouts)
        #expect(model.plan?.cycle?.focus == .volume)
    }

    @Test func scheduledPlanCanMoveOrBeUndone() async throws {
        let clock = CycleClock(Self.thursday)
        let model = try Self.makeModel(clock)
        await model.confirm(Self.draft(.volume, start: Self.thursday))
        await model.confirm(Self.draft(start: Self.monday))

        model.moveNextPlan(to: Self.monday.adding(days: 14))
        #expect(model.plan?.next?.start == Self.monday.adding(days: 14))
        model.moveNextPlan(to: Self.thursday)
        #expect(model.plan?.next?.start == Self.monday.adding(days: 14))

        model.cancelNextPlan()
        #expect(model.plan?.next == nil)
        #expect(model.plan?.cycle?.focus == .volume)
    }

    @Test func scheduledPlanStartsOnItsDateAndArchivesTheOld() async throws {
        let clock = CycleClock(Self.monday)
        let model = try Self.makeModel(clock)
        await model.confirm(Self.draft(.volume, start: Self.monday))
        let start = Self.monday.adding(days: 14)
        await model.confirm(Self.draft(start: start))

        clock.day = start
        await model.autoAdjust()

        let plan = try #require(model.plan)
        #expect(plan.next == nil)
        #expect(plan.cycle?.focus == .performance)
        #expect(plan.firstDay == start)
        #expect(model.currentWeek?.number == 1)
        #expect(plan.workouts.contains { $0.day == Self.monday })
        let archived = try #require(model.cycleSummaries.last)
        #expect(archived.replacedBy == "Performance")
        #expect(archived.doneWeeks == 2)
        #expect(archived.totalWeeks == 12)
        #expect(TrainerCycleText.summaryLine(archived) == "16/11 a 29/11 · 2 de 12 semanas · substituído por Performance")
    }

    @Test func startingNowReplacesTheCurrentPlan() async throws {
        let clock = CycleClock(Self.thursday)
        let model = try Self.makeModel(clock)
        await model.confirm(Self.draft(.volume, start: Self.thursday))
        await model.confirm(Self.draft(start: Self.monday.adding(days: 7)))

        await model.startNextPlanNow()

        #expect(model.plan?.next == nil)
        #expect(model.plan?.cycle?.focus == .performance)
        #expect(model.plan?.firstDay == Self.monday)
        #expect(model.currentWeek?.number == nil)
        #expect(TrainerPlanPageText.weekHeadline(model.currentWeek) == "Dias de entrada.")
    }

    @Test func continuousCycleRenewsWhenTheLastWeekCloses() async throws {
        let clock = CycleClock(Self.monday)
        let model = try Self.makeModel(clock)
        await model.confirm(Self.draft(.volume, weeks: 8, start: Self.monday))
        for week in 1...7 {
            clock.day = Self.monday.adding(days: week * 7)
            await model.autoAdjust()
        }
        let lastWeek = Self.monday.adding(days: 49)
        clock.day = lastWeek.adding(days: 5)

        let closed = await model.closeWeek(lastWeek)
        let repeated = await model.closeWeek(lastWeek)

        #expect(closed != nil)
        #expect(repeated?.number == closed?.number)
        let plan = try #require(model.plan)
        #expect(plan.cycleNumber == 2)
        #expect(plan.firstDay == lastWeek.adding(days: 7))
        #expect(plan.week(covering: lastWeek)?.number == 8)
        #expect(!model.cycleEnded)
        #expect(model.renewal?.number == 1)
        #expect(model.cycleReview == nil)
        let review = try #require(model.closedCycleReview)
        #expect(review.weeks.map(\.index) == Array(1...8))
        #expect(review.last == lastWeek.adding(days: 6))
        #expect(review.verdict == model.renewal?.verdict)
        #expect(closed.map { TrainerText.triggerText($0.trigger, plan: plan) } == "fim da semana 8")
        #expect(model.weekCells.map(\.number) == (1...8).map(Optional.init))
    }

    @Test func renewalAlsoHappensWhenTheAppStaysClosed() async throws {
        let clock = CycleClock(Self.monday)
        let model = try Self.makeModel(clock)
        await model.confirm(Self.draft(.volume, weeks: 8, start: Self.monday))
        for week in 1...6 {
            clock.day = Self.monday.adding(days: week * 7)
            await model.autoAdjust()
        }

        clock.day = Self.monday.adding(days: 63)
        await model.autoAdjust()

        #expect(model.plan?.cycleNumber == 2)
        #expect(model.plan?.firstDay == Self.monday.adding(days: 56))
        #expect(model.currentWeek?.number == 2)
        #expect(model.plan?.versions.last?.trigger == .weekEnded(1))
    }

    @Test func singleCycleEndsAndAsksForTheNext() async throws {
        let clock = CycleClock(Self.monday)
        let model = try Self.makeModel(clock)
        await model.confirm(Self.draft(.maintenance, weeks: 8, continuous: false, start: Self.monday))

        clock.day = Self.monday.adding(days: 55)
        #expect(!model.cycleEnded)
        clock.day = Self.monday.adding(days: 56)
        await model.autoAdjust()

        #expect(model.cycleEnded)
        #expect(model.plan?.cycleNumber == 1)
        #expect(model.runningPlan == nil)
    }

    @Test func finishedPlanIsArchivedWhenTheNextStartsOnTheWeeklyClose() async throws {
        let clock = CycleClock(Self.monday)
        let model = try Self.makeModel(clock)
        await model.confirm(Self.draft(.maintenance, weeks: 8, continuous: false, start: Self.monday))
        for week in 1...7 {
            clock.day = Self.monday.adding(days: week * 7)
            await model.autoAdjust()
        }
        let start = Self.monday.adding(days: 56)
        await model.confirm(Self.draft(start: start))
        clock.day = start.adding(days: -2)

        _ = await model.closeWeek(start.adding(days: -7))
        clock.day = start
        await model.autoAdjust()

        #expect(model.plan?.firstDay == start)
        #expect(model.cycleSummaries.count == 1)
        #expect(model.cycleSummaries.last?.last == start.adding(days: -1))
        #expect(model.cycleSummaries.last?.replacedBy == nil)
    }

    @Test func scheduledRaceCannotMovePastTheRace() async throws {
        let model = try Self.makeModel(CycleClock(Self.thursday))
        await model.confirm(Self.draft(.volume, start: Self.thursday))
        let race = Self.monday.adding(days: 62)
        var draft = Self.draft(start: Self.monday)
        draft.target = TrainerTarget(kind: .race, name: "Prova", raceId: UUID(), date: race, distanceMeters: 10_000)
        await model.confirm(draft)

        model.moveNextPlan(to: race.adding(days: 1))

        #expect(model.plan?.next?.start == Self.monday)
        #expect(TrainerStartDates.bounds(from: Self.monday, before: race).upperBound == TrainerStartDates.date(race.adding(days: -1)))
    }

    @Test func oldTextGoalOpensAsPerformance() throws {
        let plan = TrainerEngine.create(
            target: TrainerTarget(kind: .text, name: "Correr melhor", date: Self.monday.adding(days: 60), text: "Correr melhor"),
            structure: TrainerEngine.defaultStructure, strength: [], history: TrainerHistory(runs: []), today: Self.monday, now: .now,
            startMeters: 50_000, peakMeters: 60_000
        )

        let form = TrainerCycleForm(target: plan.target, plan: plan, today: Self.monday)

        #expect(form.focus == .performance)
        #expect(form.weeks == 8)
        #expect(!form.continuous)
        #expect(form.target(peakMeters: 60_000).name == "Correr melhor")
        let reopened = TrainerCycleForm(target: form.target(peakMeters: 60_000), plan: plan, today: Self.monday)
        #expect(reopened.target(peakMeters: 60_000).name == "Correr melhor")
    }

    @Test func reviewListsEveryWeekOfThePlan() async throws {
        let model = try Self.makeModel(CycleClock(Self.thursday))
        let review = model.previewPlan(Self.draft(start: Self.monday))

        #expect(model.plan == nil)
        #expect(TrainerPlanReviewText.title(review.plan) == "Performance em 12 semanas")
        let phases = TrainerPlanReviewBuilder.phases(review.plan)
        #expect(phases.map(\.range) == ["S1 a S4", "S5 a S8", "S9 a S12"])
        #expect(phases.flatMap(\.weeks).count == 12)
        #expect(phases.last?.weeks.last?.detail.contains("análise completa") == true)
        #expect(TrainerPlanReviewBuilder.firstWeek(review.plan).count == 7)
        #expect(TrainerPlanReviewBuilder.stats(review.plan)[1].value == "82 km")
    }

    @Test func planPulledDuringLoadClosesWithTheRunHistory() async throws {
        let clock = CycleClock(Self.monday)
        let source = try Self.makeModel(clock)
        await source.confirm(Self.draft(.volume, start: Self.monday))
        let remote = try #require(source.plan)
        let store = TrainerStore(
            url: FileManager.default.temporaryDirectory.appending(path: "cycle-plan-\(UUID().uuidString).json"),
            defaults: UserDefaults(suiteName: "cycle-plan-\(UUID().uuidString)")!
        )
        let container = try TrainingSchema.container(inMemory: true)
        container.mainContext.insert(ActivityRecord(
            activityId: 1, typeKey: "running", name: "Rodagem", start: TrainerStartDates.date(Self.monday), distance: 10_000, duration: 3_000
        ))
        try container.mainContext.save()
        clock.day = Self.monday.adding(days: 7)
        let model = TrainerModel(
            container: container, store: store, today: { clock.day },
            defaults: UserDefaults(suiteName: "cycle-plan-model-\(UUID().uuidString)")!, planChangeEmails: .some(nil)
        )
        model.pullRemote = { (try? store.save(remote)) != nil }

        await model.load()

        #expect(model.cycleHistory.runs.count == 1)
        #expect(model.plan?.processedActivityIds == [1])
    }

    @Test func changingARenewedCycleToARaceArchivesTheFinishedCycles() async throws {
        let clock = CycleClock(Self.monday)
        let model = try Self.makeModel(clock)
        await model.confirm(Self.draft(.volume, weeks: 8, start: Self.monday))
        for week in 1...8 {
            clock.day = Self.monday.adding(days: week * 7)
            await model.autoAdjust()
        }
        #expect(model.plan?.cycleRecords.count == 1)
        let race = TrainerTarget(kind: .race, name: "Prova", raceId: UUID(), date: clock.day.adding(days: 83), distanceMeters: 10_000)

        await model.saveEdit(TrainerEdit(target: race))

        #expect(model.plan?.cycleRecords.isEmpty == true)
        #expect(model.plan?.weekCount == 12)
        #expect(model.cycleSummaries.map(\.first) == [Self.monday])
        #expect(model.cycleSummaries.first?.last == Self.monday.adding(days: 55))
    }

    @Test func raceBeforeAPendingStartIsRefusedWhenEditing() async throws {
        let model = try Self.makeModel(CycleClock(Self.thursday))
        await model.confirm(Self.draft(start: Self.monday.adding(days: 7)))
        let start = TrainerStartDates.pending(model.plan, today: Self.thursday)

        #expect(start == Self.monday.adding(days: 7))
        #expect(TrainerStartDates.precedes(Self.monday, start: start))
        #expect(!TrainerStartDates.precedes(Self.monday.adding(days: 60), start: start))
        #expect(TrainerStartDates.pending(model.plan, today: Self.monday.adding(days: 7)) == nil)
    }
}
