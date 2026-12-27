import Foundation
import Insights
import Storage
import SwiftUI
import Testing
import LoopCore
@testable import loop

private final class EndWeekClock: @unchecked Sendable {
    var day: Day

    init(_ day: Day) {
        self.day = day
    }
}

@MainActor
@Suite struct TrainerEndWeekModelTests {
    private static let monday = Day(iso: "2026-11-16")!
    private static let structure: [Int: TrainerDayKind] = [1: .easy, 2: .threshold, 3: .easy, 4: .vo2max, 5: .off, 6: .easy, 7: .long]
    private static let target = TrainerTarget(
        kind: .race, name: "Meia", date: monday.adding(days: 16 * TrainerConstants.weekdayCount), distanceMeters: 21_097.5, goalSeconds: 5_940
    )

    private static func model(_ today: Day, next: TrainerNextPlan? = nil) async throws -> TrainerModel {
        try await model(EndWeekClock(today), next: next)
    }

    private static func model(_ clock: EndWeekClock, next: TrainerNextPlan? = nil) async throws -> TrainerModel {
        let store = TrainerStore(
            url: FileManager.default.temporaryDirectory.appending(path: "trainer-end-\(UUID().uuidString).json"),
            defaults: UserDefaults(suiteName: "trainer-end-\(UUID().uuidString)")!
        )
        var plan = TrainerEngine.create(
            target: target, structure: structure, strength: [], history: TrainerHistory(runs: []),
            today: monday, now: .now, startMeters: 60_000, peakMeters: 80_000
        )
        plan.next = next
        try store.save(plan)
        let model = TrainerModel(container: try TrainingSchema.container(inMemory: true), store: store, today: { clock.day })
        await model.load()
        return model
    }

    @Test func proposalShowsTheMissedLongAndTheClosedWeek() async throws {
        let sunday = Self.monday.adding(days: 6)
        let model = try await Self.model(sunday)
        let proposal = try #require(await model.endWeekProposal())
        #expect(proposal.action == .endWeek(Self.monday))
        #expect(proposal.summary == "Encerrar a semana 1 agora. A semana 2 sai em seguida.")
        #expect(proposal.rows.map(\.label) == ["Dom 22", "Semana 1"])
        #expect(proposal.rows.first?.after.title == TrainerEndWeekText.notDone)
        #expect(proposal.rows.last?.after.title == TrainerEndWeekText.ended)
        #expect(proposal.warning?.title.hasPrefix("O próximo longão") == true)
        try TrainerDaysVolumeSnapshotTests.save(TrainerAdjustProposalCard(proposal: proposal, showsWatchNote: true), name: "trainer-end-week-card")
        let groups = TrainerAdjustActionGroups(
            selected: nil, day: nil, isLightWeek: false, endWeekHint: TrainerEndWeekText.hint(waitsUntil: 1_200), onSelect: { _ in }
        ) { EmptyView() }
        try TrainerDaysVolumeSnapshotTests.save(groups, name: "trainer-end-week-lane")
    }

    @Test func endingShowsTheNextWeekAndClosesTheAction() async throws {
        let sunday = Self.monday.adding(days: 6)
        let model = try await Self.model(sunday)
        let next = sunday.adding(days: 1)
        #expect(model.endWeekHint != nil)
        #expect(!model.isVisible(next))
        await model.apply(try #require(await model.endWeekProposal()))
        #expect(model.isVisible(next))
        #expect(model.releasedWeekStart.mainISOWeekStart == next)
        #expect(model.endableWeek == nil)
        #expect(model.endWeekHint == nil)
        #expect(await model.endWeekProposal() == nil)
        #expect(WeeklyPublishStore(defaults: model.defaults).publishedWeek() == nil)
    }

    @Test func endingInTimeAsksForThePublication() async throws {
        let model = try await Self.model(Self.monday.adding(days: 6))
        #expect(await model.endWeek(try #require(await model.endWeekProposal())))
        #expect(model.plan?.isEndedByHand(week: Self.monday) == true)
    }

    @Test(arguments: [1, 5]) func proposalConfirmedInAnotherWeekEndsNothing(daysLater: Int) async throws {
        let sunday = Self.monday.adding(days: 6)
        let clock = EndWeekClock(sunday)
        let model = try await Self.model(clock)
        let proposal = try #require(await model.endWeekProposal())
        let before = model.plan
        clock.day = sunday.adding(days: daysLater)
        #expect(await model.endWeek(proposal) == false)
        #expect(model.plan == before)
    }

    @Test func endingStillAsksForThePublicationWhenTheNextPlanTakesOver() async throws {
        let sunday = Self.monday.adding(days: 6)
        let next = TrainerNextPlan(
            start: sunday.adding(days: 1), target: Self.target, structure: Self.structure,
            dayPreference: TrainerDayPreference(runs: 6, optional: false, offDays: [5], longDay: 7), startMeters: 60_000, peakMeters: 80_000
        )
        let model = try await Self.model(sunday, next: next)
        #expect(await model.endWeek(try #require(await model.endWeekProposal())))
        #expect(model.plan?.next == nil)
        #expect(model.plan?.isEndedByHand(week: Self.monday) == true)
    }

    @Test func actionIsHiddenBeforeFriday() async throws {
        let model = try await Self.model(Self.monday.adding(days: 3))
        #expect(model.endWeekHint == nil)
    }

    @Test func textsFollowTheCase() {
        #expect(TrainerEndWeekText.hint(waitsUntil: 1_200) == "A próxima sai agora, sem esperar as 20h")
        #expect(TrainerEndWeekText.hint(waitsUntil: nil) == "A próxima sai agora")
        #expect(TrainerEndWeekText.nextLong(18_000, repeats: true) == "O próximo longão repete os 18 km.")
        #expect(TrainerEndWeekText.nextLong(16_000, repeats: false) == "O próximo longão fica em 16 km.")
    }
}
