import Foundation
import Insights
import LoopCore
import Testing
@testable import loop

@MainActor @Suite(.serialized) struct TwoDeviceSuspensionTests {
    private let monday = Day.today().isoWeekStart
    private let cloud = FakeCloud()
    private let garmin = FakeGarminCalendar()

    private var sunday: Day { monday.adding(days: 6) }
    private var next: Day { monday.adding(days: 7) }
    private var sundayNight: Date { Calendar.current.date(bySettingHour: 21, minute: 0, second: 0, of: sunday.chartDate)! }

    private var plan: TrainerPlan {
        TrainerEngine.create(
            target: TrainerTarget(kind: .race, name: "Meia", date: monday.adding(days: 16 * 7), distanceMeters: 21_097.5, goalSeconds: 5_940),
            structure: [1: .easy, 2: .threshold, 3: .easy, 4: .vo2max, 5: .off, 6: .easy, 7: .long], strength: [], history: TrainerHistory(runs: []),
            today: monday, now: .now, startMeters: 60_000, peakMeters: 80_000
        )
    }

    private func device(
        phone: Bool, plan: TrainerPlan, firstLoadCompleted: Bool = true, prepare: (UserDefaults) -> Void = { _ in }
    ) async throws -> FakeDevice {
        let device = try FakeDevice.make(
            isPhone: phone, cloud: cloud, garmin: garmin, today: sunday, plan: plan, firstLoadCompleted: firstLoadCompleted, prepare: prepare
        )
        WeeklyPublishStore(defaults: device.defaults).markPublished(monday)
        WeeklyPublishStore(defaults: device.defaults).markEmailSent(monday)
        await device.app.trainer.load()
        return device
    }

    private func pair() async throws -> (phone: FakeDevice, pad: FakeDevice) {
        let plan = plan
        let phone = try await device(phone: true, plan: plan)
        await phone.app.remoteSync.syncNow()
        let pad = try await device(phone: false, plan: plan)
        await pad.app.remoteSync.syncNow()
        return (phone, pad)
    }

    private func suspend(_ hook: ReferenceWritableKeyPath<FakeGarminCalendar, () async throws -> Void>, while other: FakeDevice, thenFails: Bool) {
        let night = sundayNight
        garmin[keyPath: hook] = { [garmin, cloud] in
            garmin[keyPath: hook] = {}
            cloud.clock.addTimeInterval(TimeInterval(GarminSendConstants.ttlSeconds + 1))
            await other.publish(night)
            if thenFails { throw URLError(.networkConnectionLost) }
        }
    }

    private func settle(_ phone: FakeDevice, _ pad: FakeDevice) async {
        for device in [phone, pad, phone, pad] {
            await device.app.remoteSync.syncNow()
            await device.autoSend()
        }
        await phone.app.remoteSync.syncNow()
        await pad.app.remoteSync.syncNow()
    }

    private func expectOnePerDay(_ phone: FakeDevice, _ pad: FakeDevice) {
        #expect(garmin.scheduled.count == 7)
        #expect(Set(garmin.scheduled).count == garmin.scheduled.count)
        #expect(garmin.workouts.count == 7)
        #expect(phone.records == pad.records)
        #expect(Set(phone.records.values.map(\.workoutId)) == Set(garmin.workouts.map(\.id)))
        #expect(TrainerSendStore(defaults: phone.defaults).orphans().isEmpty)
    }

    @Test func workoutAdoptedDuringTheSuspensionIsNotDeleted() async throws {
        let (phone, pad) = try await pair()
        suspend(\.onScheduled, while: pad, thenFails: true)

        await phone.publish(sundayNight)

        #expect(garmin.scheduled.count == 7)
        await settle(phone, pad)
        expectOnePerDay(phone, pad)
    }

    @Test func suspendedBetweenCreatingAndSchedulingNeverSchedules() async throws {
        let (phone, pad) = try await pair()
        suspend(\.onCreated, while: pad, thenFails: false)

        await phone.publish(sundayNight)

        #expect(garmin.scheduled.count == 7)
        #expect(garmin.workouts.count == 7)
        await settle(phone, pad)
        expectOnePerDay(phone, pad)
    }

    @Test func scheduleProcessedAfterTheOtherDeviceFinishedIsCleaned() async throws {
        let (phone, pad) = try await pair()
        suspend(\.onSchedule, while: pad, thenFails: false)

        await phone.publish(sundayNight)
        await settle(phone, pad)

        expectOnePerDay(phone, pad)
    }

    @Test func orphanAloneIsRemovedAndRefusalIsNotRetriedInALoop() async throws {
        let (phone, _) = try await pair()
        await phone.publish(sundayNight)
        let store = TrainerSendStore(defaults: phone.defaults)
        store.addOrphan(garmin.add(title: "Rodagem antiga", day: next.iso))
        garmin.refusesDelete = true

        await phone.autoSend()
        await phone.autoSend()
        await phone.autoSend()

        #expect(garmin.deleteCalls == 1)
        #expect(phone.app.closedWeekSend == .none)
        garmin.refusesDelete = false
        phone.app.trainer.orphanFailures = [:]
        await phone.autoSend()
        #expect(garmin.workouts.count == 7)
        #expect(store.orphans().isEmpty)
    }

    private func addOldCopies(_ count: Int, to device: FakeDevice) {
        let store = TrainerSendStore(defaults: device.defaults)
        for index in 0..<count { store.addOrphan(garmin.add(title: "Rodagem antiga \(index)", day: next.iso)) }
    }

    @Test func oldCopiesGoOnlyAfterTheWeekAndTheEmail() async throws {
        let phone = try await device(phone: true, plan: plan)
        await phone.app.remoteSync.syncNow()
        addOldCopies(5, to: phone)
        var sentBeforeCleaning: Int?
        garmin.onDelete = { [garmin] in
            if sentBeforeCleaning == nil { sentBeforeCleaning = garmin.scheduled.filter { !$0.contains("antiga") }.count }
            await phone.app.finishWeeklyEmail()
        }

        await phone.publish(sundayNight)

        #expect(sentBeforeCleaning == 7)
        #expect(garmin.workouts.count == 7)
        #expect(cloud.weeklyEmails == [monday.iso])
        #expect(TrainerSendStore(defaults: phone.defaults).orphans().isEmpty)
        #expect(cloud.lease == nil)
    }

    @Test func cleaningStopsWhenTheBackgroundTimeRunsOut() async throws {
        let phone = try await device(phone: true, plan: plan)
        await phone.app.remoteSync.syncNow()
        addOldCopies(5, to: phone)
        phone.app.trainer.garminSends.backgroundTimeRemaining = { [garmin] in garmin.deleteCalls < 2 ? .infinity : 5 }

        await phone.publish(sundayNight)

        #expect(garmin.deleteCalls == 2)
        #expect(garmin.scheduled.filter { !$0.contains("antiga") }.count == 7)
        #expect(cloud.weeklyEmails == [monday.iso])
        #expect(TrainerSendStore(defaults: phone.defaults).orphans().count == 3)
        #expect(cloud.lease == nil)

        phone.app.trainer.garminSends.backgroundTimeRemaining = { .infinity }
        await phone.publish(sundayNight)
        #expect(garmin.workouts.count == 7)
        #expect(TrainerSendStore(defaults: phone.defaults).orphans().isEmpty)
    }

    @Test func cleaningRespectsTheBackgroundRefreshDeadline() async throws {
        let phone = try await device(phone: true, plan: plan)
        await phone.app.remoteSync.syncNow()
        addOldCopies(3, to: phone)
        phone.app.backgroundDeadline = .now.addingTimeInterval(GarminSendConstants.cleaningReserve - 1)

        await phone.publish(sundayNight)

        #expect(garmin.deleteCalls == 0)
        #expect(garmin.scheduled.filter { !$0.contains("antiga") }.count == 7)
        #expect(TrainerSendStore(defaults: phone.defaults).orphans().count == 3)

        phone.app.backgroundDeadline = nil
        await phone.publish(sundayNight)
        #expect(TrainerSendStore(defaults: phone.defaults).orphans().isEmpty)
    }

    @Test func deviceWithOlderRunsKeepsWhatTheOtherSent() async throws {
        let (phone, pad) = try await pair()
        try phone.finishRun(1, daysAgo: 1, threshold: 170)
        try pad.finishRun(2, daysAgo: 9, threshold: 155)
        await phone.publish(sundayNight)
        let sent = garmin.workouts

        await settle(phone, pad)
        #expect(garmin.workouts == sent)

        try pad.finishRun(1, daysAgo: 1, threshold: 168)
        await settle(phone, pad)
        #expect(garmin.workouts == sent)

        try pad.finishRun(3, daysAgo: 0, threshold: 175)
        await settle(phone, pad)
        #expect(garmin.workouts != sent)
        expectOnePerDay(phone, pad)
        let updated = garmin.workouts
        try phone.finishRun(3, daysAgo: 0, threshold: 174)
        await settle(phone, pad)
        #expect(garmin.workouts == updated)
    }

    @Test func planChangeGoesFromTheDeviceWithOlderRuns() async throws {
        let (phone, pad) = try await pair()
        try phone.finishRun(1, daysAgo: 1, threshold: 170)
        try pad.finishRun(2, daysAgo: 9, threshold: 155)
        try pad.setLastActivitySync(.now.addingTimeInterval(-86_400))
        await phone.publish(sundayNight)
        await pad.app.remoteSync.syncNow()
        let day = try #require(pad.app.trainer.plan?.workouts.first { $0.day > next && $0.kind == .easy && !$0.steps.isEmpty })
        var edited = day
        edited.steps[0].meters += 2_000
        edited.totalMeters += 2_000
        let before = Set(garmin.workouts.map(\.id))

        pad.app.trainer.saveWorkoutEdit(day: day.day, edited: edited, swapWith: nil)
        await pad.autoSend()

        #expect(Set(garmin.workouts.map(\.id)).subtracting(before).count == 1)
        await settle(phone, pad)
        expectOnePerDay(phone, pad)
        #expect(Set(garmin.workouts.map(\.id)).subtracting(before).count == 1)
    }

    @Test func iPadWithoutARecentActivitySyncLeavesOlderRecordsAlone() async throws {
        let (phone, pad) = try await pair()
        try phone.finishRun(1, daysAgo: 1, threshold: 170)
        await phone.publish(sundayNight)
        try pad.finishRun(2, daysAgo: 9, threshold: 155)
        try pad.setLastActivitySync(.now.addingTimeInterval(-86_400))
        await pad.app.remoteSync.syncNow()
        for (key, record) in pad.records {
            var old = record
            old.source = nil
            TrainerSendStore(defaults: pad.defaults).record(old, key: key)
        }
        let sent = garmin.workouts

        await pad.autoSend()
        #expect(garmin.workouts == sent)

        await settle(phone, pad)
        expectOnePerDay(phone, pad)
    }

    @Test func removedReplacedDayIsNotRecreatedByOlderData() async throws {
        var plan = plan
        plan.replacedDays = [sunday]
        let phone = try await device(phone: true, plan: plan)
        await phone.app.remoteSync.syncNow()
        let pad = try await device(phone: false, plan: plan)
        await phone.publish(sundayNight)
        #expect(garmin.scheduled.count == 7)

        try pad.finishRun(9, daysAgo: -Day.today().days(until: sunday), threshold: 170)
        await pad.app.remoteSync.syncNow()
        await pad.app.trainer.load()
        await pad.autoSend()
        #expect(garmin.scheduled.count == 6)

        await phone.app.remoteSync.syncNow()
        await phone.autoSend()
        #expect(garmin.scheduled.count == 6)

        try phone.setLastActivitySync(.now.addingTimeInterval(1))
        await phone.autoSend()
        #expect(garmin.scheduled.count == 7)
    }

    @Test func iPhoneSendsWithoutEverSyncingActivities() async throws {
        let phone = try await device(phone: true, plan: plan, firstLoadCompleted: false)
        try phone.setLastActivitySync(.distantPast)
        WeeklyPublishStore(defaults: phone.defaults).markPublished(next)
        phone.app.trainer.reloadPublishedWeek()

        await phone.autoSend()

        #expect(!garmin.scheduled.isEmpty)
    }

    @Test func fullAccountStillSendsFromTheIPhoneOnly() async throws {
        let (phone, pad) = try await pair()
        cloud.isOverQuota = true

        await pad.publish(sundayNight)
        #expect(garmin.scheduled.isEmpty)
        #expect(cloud.lease == nil)
        await phone.publish(sundayNight)
        await phone.publish(sundayNight)

        #expect(garmin.scheduled.count == 7)
        #expect(garmin.createdCount == 7)
        #expect(cloud.lease == nil)

        cloud.isOverQuota = false
        await settle(phone, pad)
        expectOnePerDay(phone, pad)
        #expect(garmin.createdCount == 7)
    }

    private func stored(_ why: String) -> ClaudeStoredWorkout {
        ClaudeStoredWorkout(
            workout: GeneratedStrengthWorkout(weekday: 1, group: .core, intensity: .light, minutes: 20, place: .home, exercises: [], adjustments: []),
            why: why, summary: nil
        )
    }

    private func save(_ workouts: [String: ClaudeStoredWorkout], _ defaults: UserDefaults) {
        defaults.set(try? JSONEncoder().encode(workouts), forKey: ClaudeConstants.storeKey)
    }

    private func reasons(_ device: FakeDevice) -> [String: String] {
        ClaudeStrengthStore(defaults: device.defaults).load().compactMapValues(\.why)
    }

    private func syncBoth(_ first: FakeDevice, _ second: FakeDevice) async {
        for device in [first, second, first, second] { await device.app.remoteSync.syncNow() }
    }

    @Test(arguments: [true, false]) func firstSyncKeepsWhatOnlyTheIPadHad(phoneFirst: Bool) async throws {
        let (a, b) = (next.iso, next.adding(days: 1).iso)
        let plan = plan
        let phone = try await device(phone: true, plan: plan) { save([b: stored("iphone")], $0) }
        let pad = try await device(phone: false, plan: plan) { save([a: stored("ipad"), b: stored("ipad")], $0) }

        await syncBoth(phoneFirst ? phone : pad, phoneFirst ? pad : phone)

        #expect(reasons(phone) == [a: "ipad", b: "iphone"])
        #expect(reasons(pad) == reasons(phone))

        save([b: stored("iphone")], pad.defaults)
        await syncBoth(pad, phone)
        #expect(reasons(phone) == [b: "iphone"])
        #expect(reasons(pad) == [b: "iphone"])
    }

    @Test(arguments: [true, false]) func editBeforeTheFirstSyncWinsTheSameDay(phoneFirst: Bool) async throws {
        let (a, b) = (next.iso, next.adding(days: 1).iso)
        let plan = plan
        let phone = try await device(phone: true, plan: plan) { save([a: stored("iphone")], $0) }
        let pad = try await device(phone: false, plan: plan)
        save([a: stored("editado"), b: stored("novo")], pad.defaults)

        await syncBoth(phoneFirst ? phone : pad, phoneFirst ? pad : phone)

        #expect(reasons(phone) == [a: "editado", b: "novo"])
        #expect(reasons(pad) == reasons(phone))
    }
}
