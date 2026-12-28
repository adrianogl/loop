import Foundation
import Insights
import Storage
import Testing
import LoopCore
@testable import loop

private final class PlanChangeClock: @unchecked Sendable {
    var day: Day

    init(_ day: Day) {
        self.day = day
    }
}

@MainActor @Suite struct PlanChangeEmailTests {
    private static let monday = Day(iso: "2026-11-16")!

    private static let halfMarathon = TrainerTarget(
        kind: .race, name: "Meia de Floripa", date: monday.adding(days: 16 * TrainerConstants.weekdayCount),
        distanceMeters: 21_097.5, goalSeconds: 5_940
    )

    private func workout(_ iso: String, kind: TrainerDayKind = .easy, km: Double = 8, title: String? = nil) -> TrainerWorkout {
        let name = title ?? (kind == .long ? "Longão \(Int(km)) km" : "Rodagem \(Int(km)) km")
        return TrainerWorkout(day: Day(iso: iso)!, kind: kind, title: name, totalMeters: km * 1_000, steps: [], paceLow: 300, paceHigh: 320, rationale: "")
    }

    @Test func summaryEndsWithTheTimeOfEachStep() throws {
        let threshold = TrainerWorkout(day: Day(iso: "2026-11-18")!, kind: .threshold, title: "Limiar 9 km", totalMeters: 9_000, steps: [
            TrainerStep(kind: .warmup, meters: 3_000, paceLow: 290, paceHigh: 304),
            TrainerStep(kind: .work, repeats: 3, meters: 2_000, paceLow: 245, paceHigh: 251, method: .cruiseIntervals),
            TrainerStep(kind: .recovery, repeats: 2, meters: 0, restSeconds: 120),
        ], rationale: "")
        let summary = try #require(PlanChangeEmailBuilder.workout(threshold).summary)

        #expect(summary.hasSuffix(" · Aquec. 14–16 min · 3× 8:10–8:22 · rec. 2:00"))
        #expect(summary.count <= PlanChangeEmailConstants.summaryLimit)
        #expect(PlanChangeEmailBuilder.summary(workout("2026-11-19")) == TrainerChangeNotifierText.detail(workout("2026-11-19")))
    }

    private func version(_ trigger: TrainerTrigger, summary: String = "Motivo") -> TrainerVersion {
        TrainerVersion(number: 2, createdAt: Date(timeIntervalSince1970: 0), trigger: trigger, summary: summary, changes: [])
    }

    @Test func listsOnlyDaysWhoseContentChangedFromToday() {
        let today = Day(iso: "2026-12-01")!
        let before = [
            workout("2026-11-30", km: 6), workout("2026-12-01"), workout("2026-12-03", km: 10),
            workout("2026-12-05", kind: .long, km: 20), workout("2026-12-06", title: "Nome antigo"),
        ]
        let after = [
            workout("2026-11-30", km: 9), workout("2026-12-01"), workout("2026-12-04", km: 6),
            workout("2026-12-05", kind: .long, km: 16), workout("2026-12-06", title: "Nome novo"),
        ]
        let changes = PlanChangeEmailBuilder.changes(before: before, after: after, from: today)
        #expect(changes.map(\.day) == ["2026-12-03", "2026-12-04", "2026-12-05"])
        #expect(changes[0].after == nil)
        #expect(changes[1].before == nil)
        #expect(changes[2].before?.title == "Longão 20 km")
        #expect(changes[2].after?.km == 16)
        #expect(changes[2].after?.pace != nil)
    }

    @Test func listsOnlyDaysInsideTheDetailWindow() {
        let today = Day(iso: "2026-12-01")!
        let after = (0..<40).map { workout(today.adding(days: $0).iso) }
        let changes = PlanChangeEmailBuilder.changes(before: [], after: after, from: today)
        #expect(changes.count == TrainerEngine.detailDays)
        #expect(changes.last?.day == today.adding(days: TrainerEngine.detailDays - 1).iso)
    }

    @Test func mixedChangeListsOnlyTheNearDays() {
        let today = Day(iso: "2026-12-07")!
        let before = [workout("2026-12-10", km: 8), workout("2026-12-26", kind: .long, km: 20), workout("2027-02-06", kind: .long, km: 24)]
        let after = [workout("2026-12-10", km: 10), workout("2026-12-26", kind: .long, km: 18), workout("2027-02-06", kind: .long, km: 22)]
        let changes = PlanChangeEmailBuilder.changes(before: before, after: after, from: today)
        #expect(changes.map(\.day) == ["2026-12-10"])
    }

    @Test func distantChangeOnlySendsNoEmail() {
        let today = Day(iso: "2026-12-07")!
        let plan = TrainerPlan(
            target: Self.halfMarathon, structure: [:], paces: TrainerPaces(easy: 330, long: 340, threshold: 270, vo2max: 250),
            weeks: [TrainerWeek(
                index: 4, start: Day(iso: "2026-12-07")!, phase: .base, isRecovery: false, plannedMeters: 40_000, longMeters: 16_000,
                thresholdFocus: "", vo2Focus: ""
            )],
            workouts: [workout("2026-12-10"), workout("2026-12-26", kind: .long, km: 18), workout("2027-03-01", km: 6)], versions: []
        )
        let before = [workout("2026-12-10"), workout("2026-12-26", kind: .long, km: 20)]
        #expect(PlanChangeEmailBuilder.email(before: before, after: plan, versions: [], kind: .manualEdit, today: today, now: .now) == nil)
    }

    @Test func mapsTriggersToKindsAndSkipsInternalRebuilds() {
        #expect(PlanChangeEmailBuilder.kind(version(.created)) == .newPlan)
        #expect(PlanChangeEmailBuilder.kind(version(.readiness(day: Self.monday, score: 30))) == .dayAdjust)
        #expect(PlanChangeEmailBuilder.kind(version(.workout(activityId: 1, day: Self.monday))) == .signals)
        #expect(PlanChangeEmailBuilder.kind(version(.weekRevisited(3))) == .signals)
        #expect(PlanChangeEmailBuilder.kind(version(.request(TrainerRequest(category: .travel, text: "viagem", from: Self.monday)))) == .adjustPlan)
        #expect(PlanChangeEmailBuilder.kind(version(.request(TrainerRequest(category: .other, text: "", from: Self.monday)))) == nil)
        #expect(PlanChangeEmailBuilder.kind(version(.weekEnded(3), summary: "Semana fechada.")) == nil)
    }

    @Test func emailNeedsAnEventAndAChangedDay() throws {
        let today = Day(iso: "2026-12-01")!
        let plan = TrainerPlan(
            target: Self.halfMarathon, structure: [:], paces: TrainerPaces(easy: 330, long: 340, threshold: 270, vo2max: 250),
            weeks: [TrainerWeek(
                index: 3, start: Day(iso: "2026-11-30")!, phase: .base, isRecovery: false, plannedMeters: 40_000, longMeters: 16_000,
                thresholdFocus: "", vo2Focus: ""
            )],
            workouts: [workout("2026-12-05", kind: .long, km: 16)], versions: []
        )
        let before = [workout("2026-12-05", kind: .long, km: 20)]
        let rules = [version(.request(TrainerRequest(category: .other, text: "", from: today)))]
        #expect(PlanChangeEmailBuilder.email(before: before, after: plan, versions: rules, kind: nil, today: today, now: .now) == nil)
        #expect(PlanChangeEmailBuilder.email(before: plan.workouts, after: plan, versions: [], kind: .manualEdit, today: today, now: .now) == nil)
        let timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        let email = try #require(PlanChangeEmailBuilder.email(
            before: before, after: plan, versions: [version(.lightWeek(today), summary: "Semana leve\npor pedido")], kind: nil, today: today,
            now: Date(timeIntervalSince1970: 1_796_000_000), timeZone: timeZone, id: { UUID(uuidString: "6F1C2B0A-8D4E-4C1A-9B2F-3E5D7A9C1B20")! }
        ))
        #expect(email.kind == .adjustPlan)
        #expect(email.reason == "Semana leve por pedido")
        #expect(email.planLabel == "semana 3 de 1")
        #expect(email.occurredAt.hasSuffix("-03:00"))
        let json = try #require(PlanChangeEmailBuilder.encode(email).flatMap { String(data: $0, encoding: .utf8) })
        #expect(json.contains("\"eventId\":\"6F1C2B0A-8D4E-4C1A-9B2F-3E5D7A9C1B20\""))
        #expect(json.contains("\"kind\":\"adjustPlan\""))
    }

    @Test func queueKeepsTheNewestTwentyAndDropsOldOnes() {
        let defaults = UserDefaults(suiteName: "plan-email-\(UUID())")!
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let store = PlanChangeEmailStore(defaults: defaults, now: { now })
        let email = { (id: String) in
            PlanChangeEmail(eventId: id, occurredAt: "2026-12-01T07:00:00-03:00", kind: .signals, reason: "x", planLabel: nil, changes: [])
        }
        (0..<25).forEach { store.enqueue(email("e\($0)")) }
        #expect(store.pending().map(\.email.eventId).first == "e5")
        #expect(store.pending().count == 20)
        store.remove(eventId: "e5")
        #expect(store.pending().count == 19)
        now = now.addingTimeInterval(8 * 24 * 3600)
        #expect(PlanChangeEmailStore(defaults: defaults, now: { now }).pending().isEmpty)
    }

    @Test func unverifiedQueueKeepsOnlyTheNewestEvent() {
        let defaults = UserDefaults(suiteName: "plan-email-\(UUID())")!
        let store = PlanChangeEmailStore(defaults: defaults)
        (0..<5).forEach {
            store.enqueue(PlanChangeEmail(eventId: "e\($0)", occurredAt: "2026-12-01T07:00:00-03:00", kind: .signals, reason: "x", planLabel: nil, changes: []))
        }
        store.keepNewest()
        #expect(store.pending().map(\.email.eventId) == ["e4"])
    }

    private func model(
        emails: PlanChangeEmailStore?, defaults: UserDefaults, clock: PlanChangeClock, url: URL? = nil
    ) throws -> TrainerModel {
        let store = TrainerStore(
            url: url ?? FileManager.default.temporaryDirectory.appending(path: "plan-email-\(UUID().uuidString).json"), defaults: defaults
        )
        return TrainerModel(
            container: try TrainingSchema.container(inMemory: true), store: store, today: { clock.day }, defaults: defaults,
            planChangeEmails: .some(emails)
        )
    }

    @Test func queuesOneEmailPerUserChangeAndNoneForInternalRebuilds() async throws {
        let defaults = UserDefaults(suiteName: "plan-email-\(UUID())")!
        let emails = PlanChangeEmailStore(defaults: defaults)
        let clock = PlanChangeClock(Self.monday)
        let model = try model(emails: emails, defaults: defaults, clock: clock)
        var calls = 0
        model.onPlanChangeEmail = { calls += 1 }
        await model.createPlan(
            target: Self.halfMarathon, structure: TrainerEngine.defaultStructure, strength: [], startMeters: 60_000, peakMeters: 80_000
        )
        #expect(emails.pending().map(\.email.kind) == [.newPlan])
        await model.load()
        #expect(emails.pending().count == 1)
        let day = try #require(model.plan?.workouts.first { $0.day > Self.monday && $0.kind == .easy })
        var edited = day
        edited.totalMeters += 2_000
        model.saveWorkoutEdit(day: day.day, edited: edited, swapWith: nil)
        let pending = emails.pending()
        #expect(pending.map(\.email.kind) == [.newPlan, .manualEdit])
        #expect(pending.last?.email.changes.map(\.day) == [day.day.iso])
        #expect(Set(pending.map(\.email.eventId)).count == 2)
        #expect(calls == 2)
        model.saveWorkoutEdit(day: day.day, edited: edited, swapWith: nil)
        #expect(emails.pending().count == 2)
    }

    @Test func toggleOffQueuesNothing() async throws {
        let defaults = UserDefaults(suiteName: "plan-email-\(UUID())")!
        let emails = PlanChangeEmailStore(defaults: defaults)
        NotificationPreferences(defaults: defaults).setPlanChangeEmail(false)
        let off = try model(emails: emails, defaults: defaults, clock: PlanChangeClock(Self.monday))
        await off.createPlan(
            target: Self.halfMarathon, structure: TrainerEngine.defaultStructure, strength: [], startMeters: 60_000, peakMeters: 80_000
        )
        #expect(emails.pending().isEmpty)
    }

    @Test func planFromAnotherDeviceQueuesNothingOnReload() async throws {
        let defaults = UserDefaults(suiteName: "plan-email-\(UUID())")!
        let url = FileManager.default.temporaryDirectory.appending(path: "plan-email-\(UUID().uuidString).json")
        let emails = PlanChangeEmailStore(defaults: defaults)
        let clock = PlanChangeClock(Self.monday)
        let phone = try model(emails: emails, defaults: defaults, clock: clock, url: url)
        let pad = try model(emails: nil, defaults: defaults, clock: clock, url: url)
        await phone.load()
        await pad.createPlan(
            target: Self.halfMarathon, structure: TrainerEngine.defaultStructure, strength: [], startMeters: 60_000, peakMeters: 80_000
        )
        phone.reloadFromStore()
        #expect(phone.plan != nil)
        #expect(emails.pending().isEmpty)
        var rebuilt = try #require(phone.plan)
        let created = try #require(rebuilt.versions.first?.createdAt)
        rebuilt.versions = [TrainerVersion(number: 1, createdAt: created.addingTimeInterval(3_600), trigger: .created, summary: "Plano novo", changes: [])]
        let index = try #require(rebuilt.workouts.firstIndex { $0.day > Self.monday && $0.kind == .easy })
        rebuilt.workouts[index].totalMeters += 2_000
        try TrainerStore(url: url, defaults: defaults).save(rebuilt)
        phone.reloadFromStore()
        #expect(phone.plan?.versions.first?.createdAt == rebuilt.versions.first?.createdAt)
        #expect(emails.pending().isEmpty)
    }

    @Test func sameVersionOnTwoDevicesHasTheSameEventId() throws {
        let created = Self.monday.chartDate
        var plan = TrainerEngine.create(
            target: Self.halfMarathon, structure: TrainerEngine.defaultStructure, strength: [], history: TrainerHistory(runs: []),
            today: Self.monday, now: created, startMeters: 60_000, peakMeters: 80_000
        )
        let first = try #require(plan.versions.first)
        let closing = TrainerVersion(number: 2, createdAt: created.addingTimeInterval(3_600), trigger: .weekEnded(1), summary: "Semana 1", changes: [])
        var later = closing
        later.createdAt = created.addingTimeInterval(9_000)
        let next = TrainerVersion(number: 3, createdAt: later.createdAt, trigger: .weekEnded(1), summary: "Semana 1", changes: [])
        let id = PlanChangeEventId.make(plan: plan, version: closing)

        #expect(PlanChangeEventId.make(plan: plan, version: later) == id)
        #expect(PlanChangeEventId.make(plan: plan, version: next) != id)
        #expect(PlanChangeEventId.make(plan: plan, version: first) == PlanChangeEventId.make(plan: plan, version: first))
        #expect(PlanChangeEventId.make(plan: plan, version: nil) != PlanChangeEventId.make(plan: plan, version: nil))
        plan.versions[0].createdAt = created.addingTimeInterval(60)
        #expect(PlanChangeEventId.make(plan: plan, version: closing) != id)
    }

    @Test func mfitSyncQueuesNoEmail() async throws {
        let defaults = UserDefaults(suiteName: "plan-email-\(UUID())")!
        let emails = PlanChangeEmailStore(defaults: defaults)
        let model = try model(emails: emails, defaults: defaults, clock: PlanChangeClock(Self.monday))
        await model.createPlan(
            target: Self.halfMarathon, structure: TrainerEngine.defaultStructure, strength: [], startMeters: 60_000, peakMeters: 80_000
        )
        await model.syncStrength([TrainerStrengthSession(weekday: 2, group: .upper, legLoad: .light, name: "Peito", source: .mfit)])
        #expect(model.plan?.strength.contains { $0.source == .mfit } == true)
        #expect(emails.pending().map(\.email.kind) == [.newPlan])
    }
}
