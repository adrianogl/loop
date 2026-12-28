import Foundation
import Insights
import LoopCore
import Storage
import Testing
@testable import loop

@MainActor
@Suite(.serialized) struct WeekClosingTests {
    private typealias F = WeekClosingFixture
    private typealias T = WeekClosingText

    private static func expectEqual(_ closing: WeekClosing, _ email: WeeklyEmailPayload) {
        #expect(closing.payload.closed == email.closed)
        #expect(closing.payload.analysis == email.analysis)
        #expect(closing.payload.next == email.next)
        #expect(closing.payload.watch == email.watch)
    }

    @Test func partialWeekShowsTheEmailContent() async throws {
        let fixture = try await F.make(long: false)
        await fixture.refresh()
        let closing = try #require(fixture.app.weekClosings.week(F.closed))
        Self.expectEqual(closing, try await fixture.email())

        #expect(closing.number == 6)
        #expect(closing.nextNumber == 7)
        #expect(T.headline(closing) == "Semana 6 fechada.")
        #expect(T.numbers(closing.payload.closed).map { $0.value + $0.suffix } == ["5 de 6", "2 de 2", "2 de 2"])
        #expect(T.cardDetail(closing).contains("7 de 8 treinos · longão não fechou · nota "))
        let rows = fixture.rows(closing)
        let long = try #require(rows.runs.last)
        #expect(long.done == T.notDone)
        #expect(long.doneTone == .attention)
        #expect(long.isPending)
        #expect(rows.runs.first?.isRest == true)
        #expect(rows.runs.dropFirst().allSatisfy { $0.route == .day($0.day.iso) })
        #expect(rows.runs[1].done.contains("FC 158"))
        #expect(rows.runs[1].score != nil && rows.runs[1].load != nil && rows.runs[1].zone != nil)
        #expect(rows.strength.map(\.done) == ["✓ 52 min · FC 112", "✓ 44 min · FC 104"])
        #expect(rows.strength.allSatisfy { if case .workout = $0.route { true } else { false } })
        #expect(rows.extras.isEmpty)
        #expect(!closing.payload.next.runs.isEmpty && !closing.payload.next.strength.isEmpty)
    }

    @Test func fullWeekShowsTheEmailContent() async throws {
        let fixture = try await F.make()
        await fixture.refresh()
        let closing = try #require(fixture.app.weekClosings.week(F.closed))
        Self.expectEqual(closing, try await fixture.email())
        #expect(closing.longClosed == true)
        #expect(fixture.rows(closing).runs.dropFirst().allSatisfy { !$0.isPending })
        #expect(T.cardDetail(closing).contains("8 de 8 treinos · longão feito"))
    }

    @Test func weekEndedByHandClosesOnTheDeviceWithoutPublishing() async throws {
        let sunday = F.next.adding(days: -1)
        let fixture = try await F.make(today: sunday, long: false, published: false)
        #expect(fixture.app.trainer.lastClosedStart == F.closed.adding(days: -7))
        #expect(await fixture.app.trainer.endWeek(try #require(await fixture.app.trainer.endWeekProposal())))
        #expect(fixture.app.trainer.lastClosedStart == F.closed)
        await fixture.refresh()
        let closing = try #require(fixture.app.weekClosings.week(F.closed))
        Self.expectEqual(closing, try await fixture.email(trigger: .manual))
        #expect(closing.payload.trigger == .manual)
        #expect(fixture.rows(closing).runs.last?.done == T.notDone)
        #expect(WeeklyPublishStore(defaults: fixture.app.trainer.defaults).publishedWeek() == nil)
        #expect(fixture.app.closedWeekHeader?.closing == closing)
    }

    @Test func weekClosedBeforeItsLastDayKeepsTheOpenDayUntilItPasses() async throws {
        let fixture = try await F.make(today: F.next.adding(days: -1), long: false)
        await fixture.refresh()
        let early = try #require(fixture.app.weekClosings.week(F.closed))
        #expect(fixture.rows(early).runs.last?.done == T.upcoming)
        #expect(!WeekClosingRule.isSettled(early))
        fixture.clock.day = F.next
        #expect(fixture.rows(early).runs.last?.done == T.notDone)
        await fixture.refresh()
        let late = try #require(fixture.app.weekClosings.week(F.closed))
        #expect(WeekClosingRule.isSettled(late))
        #expect(late.payload.closed.days.last?.status == .missed)
    }

    @Test func weekWithoutStrength() async throws {
        let fixture = try await F.make(strength: false)
        await fixture.refresh()
        let closing = try #require(fixture.app.weekClosings.week(F.closed))
        Self.expectEqual(closing, try await fixture.email())
        #expect(fixture.rows(closing).strength.isEmpty)
        #expect(!T.numbers(closing.payload.closed).contains { $0.title == T.strength })
    }

    @Test func weekWithoutPlanKeepsTheCopyMadeAtTheClosing() async throws {
        let fixture = try await F.make(strength: false, plan: false)
        #expect(fixture.app.closedWeekHeader == nil)
        await fixture.refresh()
        #expect(fixture.app.weekClosings.week(F.closed) == nil)
        await fixture.app.recordClosing(
            WeeklyPublishDecision(closedStart: F.closed, nextStart: F.next, trigger: .time), report: nil, now: F.noon(F.next)
        )
        let closing = try #require(fixture.app.closedWeekHeader?.closing)
        Self.expectEqual(closing, try await fixture.email())
        #expect(closing.number == nil)
        #expect(T.headline(closing) == "Semana fechada.")
        #expect(!T.hasNext(closing))
        #expect(fixture.rows(closing).runs.contains { $0.planned == T.noPlan && $0.route != nil })
    }

    @Test func nextPlanTakingOverKeepsTheClosedWeek() async throws {
        let fixture = try await F.make(today: F.next.adding(days: -1), long: false, published: false)
        var plan = try #require(fixture.app.trainer.plan)
        plan.next = TrainerNextPlan(
            start: F.next, target: F.target, structure: F.structure, dayPreference: plan.dayPreference, startMeters: 60_000, peakMeters: 80_000
        )
        fixture.app.trainer.persist(plan)
        #expect(await fixture.app.trainer.endWeek(try #require(await fixture.app.trainer.endWeekProposal())))
        #expect(fixture.app.trainer.plan?.next == nil)
        await fixture.refresh()
        let closing = try #require(fixture.app.weekClosings.week(F.closed))
        Self.expectEqual(closing, try await fixture.email())
        #expect(closing.number == 6)
        #expect(closing.nextNumber == 1)
        #expect(closing.payload.closed.days.filter { $0.planned != nil }.count == 6)
        #expect(T.headline(closing) == "Semana 6 fechada.")
    }

    @Test func replacedPlanKeepsTheSavedCopy() async throws {
        let fixture = try await F.make(long: false)
        await fixture.refresh()
        let saved = try #require(fixture.app.weekClosings.week(F.closed))
        await fixture.app.trainer.createPlan(target: F.target, structure: F.structure, strength: [], startMeters: 60_000, peakMeters: 80_000)
        #expect(!fixture.app.trainer.weekGroups.contains { $0.start == F.closed })
        await fixture.refresh()
        #expect(fixture.app.weekClosings.week(F.closed) == saved)
        #expect(fixture.app.closedWeekHeader?.title == "Semana 6 fechada")
        #expect(fixture.rows(saved).runs[1].route != nil)
        #expect(WeekClosingModel(store: WeekClosingStore(url: fixture.app.scope.weekClosingsURL, stamps: nil)).week(F.closed) == saved)
    }

    @Test func reclosingUpdatesTheCopy() async throws {
        let fixture = try await F.make(long: false)
        await fixture.refresh()
        let before = try #require(fixture.app.weekClosings.week(F.closed))
        let long = try #require(fixture.app.trainer.plan?.workouts.first { $0.day == F.closed.adding(days: 6) })
        let context = fixture.app.trainer.container.mainContext
        context.insert(ActivityRecord(
            activityId: 900, typeKey: "running", name: "Corrida", start: long.day.chartDate.addingTimeInterval(25_200), distance: long.totalMeters,
            duration: long.totalMeters * 0.3, localDay: long.day.iso
        ))
        try context.save()
        await fixture.app.trainer.load()
        await fixture.refresh()
        let after = try #require(fixture.app.weekClosings.week(F.closed))
        #expect(after.payload.closed.runs == before.payload.closed.runs + 1)
        #expect(after.longClosed == true)
        #expect(after.payload.closed.strengthDays == before.payload.closed.strengthDays)
    }

    @Test func oldWeekIsComputedOnceAndKept() async throws {
        let fixture = try await F.make()
        let old = F.closed.adding(days: -7)
        await fixture.refresh(old)
        let closing = try #require(fixture.app.weekClosings.week(old))
        #expect(closing.number == 5)
        #expect(old != fixture.app.trainer.lastClosedStart)
        #expect(!WeekClosingRule.recomputes(isLast: false, isInPlan: true, copy: closing, planStamp: closing.planStamp, persists: true))
        await fixture.refresh(F.next)
        #expect(fixture.app.weekClosings.week(F.next) == nil)
    }

    @Test func cardStaysOnTopUntilTheFirstWorkoutOfTheNewWeek() async throws {
        let fixture = try await F.make()
        #expect(!fixture.app.trainer.hasStartedReleasedWeek)
        #expect(fixture.app.closedWeekHeader?.start == F.closed)
        let context = fixture.app.trainer.container.mainContext
        context.insert(ActivityRecord(
            activityId: 901, typeKey: "strength_training", name: "Força", start: F.next.chartDate.addingTimeInterval(25_200), duration: 1_800, localDay: F.next.iso
        ))
        try context.save()
        await fixture.app.trainer.load()
        #expect(fixture.app.trainer.hasStartedReleasedWeek)
        #expect(fixture.app.closedWeekHeader?.start == F.closed)
    }

    @Test func columnFollowsTheAvailableSpace() {
        #expect(WeekClosingRule.isSideBySide(CGSize(width: 1_590, height: 1_192)))
        #expect(WeekClosingRule.isSideBySide(CGSize(width: 1_270, height: 1_130)))
        #expect(!WeekClosingRule.isSideBySide(CGSize(width: 1_192, height: 1_590)))
        #expect(!WeekClosingRule.isSideBySide(CGSize(width: 795, height: 1_192)))
        #expect(!WeekClosingRule.isSideBySide(CGSize(width: 780, height: 700)))
        #expect(!WeekClosingRule.isSideBySide(CGSize(width: 440, height: 956)))
        #expect(WeekClosingRule.isWide(CGSize(width: 1_192, height: 1_590)))
        #expect(!WeekClosingRule.isWide(CGSize(width: 440, height: 956)))
    }

    @Test func appleHealthWeekNeverLeavesTheDevice() async throws {
        let fixture = try await F.make(watch: .appleWatch)
        await fixture.refresh()
        #expect(fixture.app.weekClosings.week(F.closed)?.isShareable == false)
        let store = WeekClosingStore(url: fixture.app.scope.weekClosingsURL, stamps: nil)
        #expect(!store.document().weeks.isEmpty)
        #expect(WeekClosingSyncStore(store: store, defaults: fixture.app.trainer.defaults).pendingBlobs().isEmpty)
    }

    @Test func copyReachesTheOtherDevice() async throws {
        let fixture = try await F.make()
        await fixture.refresh()
        let closing = try #require(fixture.app.weekClosings.week(F.closed))
        #expect(closing.isShareable)
        let sender = WeekClosingSyncStore(
            store: WeekClosingStore(url: fixture.app.scope.weekClosingsURL, stamps: nil), defaults: UserDefaults(suiteName: "closing-a-\(UUID().uuidString)")!
        )
        let blob = try #require(sender.pendingBlobs().first)
        #expect(sender.handles(blob.id))
        sender.markBlobsPushed([blob])
        #expect(sender.pendingBlobs().isEmpty)
        let url = FileManager.default.temporaryDirectory.appending(path: "closing-\(UUID().uuidString).json")
        let receiver = WeekClosingSyncStore(store: WeekClosingStore(url: url, stamps: nil), defaults: UserDefaults(suiteName: "closing-b-\(UUID().uuidString)")!)
        #expect(receiver.apply(blob))
        #expect(!receiver.apply(blob))
        #expect(receiver.pendingBlobs().isEmpty)
        #expect(WeekClosingModel(store: receiver.store).week(F.closed)?.hasSameContent(as: closing) == true)
    }

    @Test func storeKeepsTheNewestWeeksWithinTheLimit() async throws {
        let fixture = try await F.make()
        await fixture.refresh()
        let closing = try #require(fixture.app.weekClosings.week(F.closed))
        let weeks = (0..<40).map { index in
            WeekClosing(
                start: F.closed.adding(days: -7 * index).iso, number: index, nextNumber: nil, updatedAt: closing.updatedAt, payload: closing.payload, load: nil,
                plannedLoad: nil, days: closing.days, longClosed: nil, isShareable: true, planStamp: nil
            )
        }
        let kept = WeekClosingStore.limited(weeks.shuffled())
        #expect(kept.count == WeekClosingConstants.maximumWeeks)
        #expect(kept.first?.start == F.closed.iso)
        #expect(try #require(WeekClosingStore.encode(WeekClosingDocument(weeks: kept))).count <= WeekClosingConstants.maximumBytes)
    }

    @Test func cycleTextIsNotRepeatedWhenThePageShowsTheCard() throws {
        let partial = try #require(TrainerCyclePartialFixtures.all.first?.1)
        let load = WeeklyReviewSection(title: "Carga e recuperação", text: "Prontidão média 72: boa.")
        let sections = TrainerCyclePartialText.sections(
            [WeeklyReviewSection(title: "O que foi bem", text: "a"), WeeklyReviewSection(title: "O que não fechou", text: "b"), load, WeeklyReviewSection(title: "O que muda", text: "c")],
            partial: partial
        ).map { WeeklyEmailSection(title: $0.title, text: $0.text) }
        let shown = WeekClosingText.analysis(sections, partial: partial)
        #expect(shown.map(\.title) == ["O que foi bem", "O que não fechou", "Carga e recuperação", "O que muda"])
        #expect(shown[2].text == load.text)
        #expect(WeekClosingText.analysis(sections, partial: nil) == sections)
    }

    @Test func watchLineRepeatsTheEmail() {
        let watch = WeeklyEmailWatch(count: 8, runs: 6, strength: 2, from: "2026-12-21", to: "2026-12-27")
        #expect(T.watch(watch) == "No relógio: 8 treinos")
        #expect(T.watchDetail(watch) == "6 corridas e 2 de força, seg 21/12 a dom 27/12. A semana anterior saiu da Garmin.")
    }

    @Test func plannedLineReadsTheSizeBeforeThePace() {
        func day(_ detail: String?) -> WeeklyEmailClosedDay {
            WeeklyEmailClosedDay(day: "2026-12-15", weekday: "Ter 15", planned: WeeklyEmailEntry(title: "Limiar 9 km", detail: detail), done: nil, score: nil, status: .missed)
        }
        #expect(T.planned(day("5 × 1 km · 4:16–4:22/km"), kilometers: 9) == "9 km, com 5 × 1 km · 4:16–4:22/km")
        #expect(T.planned(day("4:53–5:07/km"), kilometers: 9) == "9 km · 4:53–5:07/km")
        #expect(T.planned(day(nil), kilometers: 9) == "9 km")
        #expect(T.title(day(nil), run: nil) == "Limiar")
    }

    @Test func planCreatedOnTheClosingSundayKeepsTheCopy() async throws {
        let sunday = F.next.adding(days: -1)
        let fixture = try await F.make(today: sunday, long: false)
        await fixture.refresh()
        let saved = try #require(fixture.stored)
        #expect(saved.number == 6)
        fixture.app.trainer.deletePlan()
        await fixture.app.trainer.createPlan(
            target: F.target, structure: F.structure, strength: [], startMeters: 60_000, peakMeters: 80_000, start: sunday
        )
        #expect(fixture.app.trainer.closedWeek(F.closed) != nil)
        await fixture.refresh()
        #expect(fixture.stored == saved)
        #expect(fixture.app.weekClosings.week(F.closed) == saved)
        await fixture.app.recordClosing(
            WeeklyPublishDecision(closedStart: F.closed, nextStart: F.next, trigger: .time), report: nil, now: F.noon(F.next)
        )
        #expect(fixture.stored == saved)
        #expect(fixture.app.closedWeekHeader?.title == "Semana 6 fechada")
    }

    @Test func copyWithoutPlanStampFollowsTheCreationDate() async throws {
        let fixture = try await F.make()
        await fixture.refresh()
        let closing = try #require(fixture.stored)
        let old = WeekClosing(
            start: closing.start, number: closing.number, nextNumber: closing.nextNumber, updatedAt: closing.updatedAt, payload: closing.payload,
            load: closing.load, plannedLoad: closing.plannedLoad, days: closing.days, longClosed: closing.longClosed, isShareable: true, planStamp: nil
        )
        let data = try JSONEncoder().encode(old)
        #expect(try JSONDecoder().decode(WeekClosing.self, from: data) == old)
        let updated = Int(old.updatedAt.timeIntervalSince1970)
        #expect(WeekClosingRule.isSamePlan(old, planStamp: updated - 60))
        #expect(!WeekClosingRule.isSamePlan(old, planStamp: updated + 60))
        #expect(!WeekClosingRule.isSamePlan(closing, planStamp: updated - 60))
    }

    @Test func deviceWithoutRecentActivitiesOnlyShowsTheClosing() async throws {
        let fixture = try await F.make(long: false, synced: Date.now.addingTimeInterval(-3 * 86_400))
        await fixture.refresh()
        #expect(fixture.app.weekClosings.week(F.closed)?.number == 6)
        #expect(fixture.stored == nil)
        try fixture.syncActivities()
        await fixture.refresh()
        #expect(fixture.stored?.number == 6)
    }

    @Test func publicationSavesWithoutRecentActivities() async throws {
        let fixture = try await F.make(synced: nil)
        await fixture.app.recordClosing(
            WeeklyPublishDecision(closedStart: F.closed, nextStart: F.next, trigger: .time), report: nil, now: F.noon(F.next)
        )
        #expect(fixture.stored?.number == 6)
    }

    @Test func deviceWaitsForTheRemotePullToSave() async throws {
        let fixture = try await F.make()
        fixture.app.remoteSync.accountToken = { "token-de-teste" }
        await fixture.refresh()
        #expect(fixture.app.weekClosings.week(F.closed)?.number == 6)
        #expect(fixture.stored == nil)
        await fixture.app.remoteSync.syncNow()
        #expect(fixture.app.remoteSync.lastPull != nil)
        await fixture.refresh()
        #expect(fixture.stored?.number == 6)
    }

    @Test(arguments: [false, true]) func copyArrivingDuringTheCalculationWins(publishes: Bool) async throws {
        let phone = try await F.make()
        await phone.refresh()
        let arrived = try #require(phone.stored)
        let tablet = try await F.make(long: false)
        let run = Task {
            if publishes {
                await tablet.app.recordClosing(
                    WeeklyPublishDecision(closedStart: F.closed, nextStart: F.next, trigger: .time), report: nil, now: F.noon(F.next).addingTimeInterval(60)
                )
            } else {
                await tablet.app.refreshClosing(F.closed, now: F.noon(F.next).addingTimeInterval(60))
            }
        }
        await Task.yield()
        #expect(tablet.stored == nil)
        tablet.store(arrived)
        await run.value
        #expect(tablet.stored == arrived)
        #expect(tablet.app.weekClosings.week(F.closed) == arrived)
    }

    @Test func planArrivingDuringTheCalculationDiscardsTheResult() async throws {
        let fixture = try await F.make(long: false)
        let run = Task { await fixture.refresh() }
        await Task.yield()
        let start = F.next.adding(days: -1)
        fixture.app.trainer.persist(TrainerEngine.create(
            target: F.target, structure: F.structure, strength: [], history: TrainerHistory(runs: []), today: start, now: .now, startMeters: 60_000, peakMeters: 80_000
        ))
        await run.value
        #expect(fixture.stored == nil)
        #expect(fixture.app.weekClosings.week(F.closed) == nil)
    }
}
