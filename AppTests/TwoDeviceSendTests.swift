import Foundation
import Insights
import LoopCore
import Testing
@testable import loop

@MainActor @Suite(.serialized) struct TwoDeviceSendTests {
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

    private func device(phone: Bool, garmin: Bool = true, plan: TrainerPlan? = nil, hasAccount: Bool = true) async throws -> FakeDevice {
        let device = try FakeDevice.make(
            isPhone: phone, cloud: cloud, garmin: garmin ? self.garmin : nil, today: sunday, plan: plan ?? self.plan, hasAccount: hasAccount
        )
        WeeklyPublishStore(defaults: device.defaults).markPublished(monday)
        WeeklyPublishStore(defaults: device.defaults).markEmailSent(monday)
        await device.app.trainer.load()
        return device
    }

    private func pair(padHasGarmin: Bool = true) async throws -> (phone: FakeDevice, pad: FakeDevice) {
        let plan = plan
        let phone = try await device(phone: true, plan: plan)
        await phone.app.remoteSync.syncNow()
        let pad = try await device(phone: false, garmin: padHasGarmin, plan: plan)
        await pad.app.remoteSync.syncNow()
        return (phone, pad)
    }

    private func expectNoDuplicates(_ count: Int = 7) {
        #expect(garmin.scheduled.count == count)
        #expect(Set(garmin.scheduled).count == garmin.scheduled.count)
    }

    @Test func iPadClosesSendsAndEmailsAndTheIPhoneHasNothingLeft() async throws {
        let (phone, pad) = try await pair()

        await pad.publish(sundayNight)

        #expect(pad.publishedWeek == next)
        expectNoDuplicates()
        #expect(cloud.weeklyEmails == [next.adding(days: -7).iso])
        #expect(pad.app.closedWeekSend == .none)
        #expect(cloud.lease == nil)

        await pad.app.remoteSync.waitForScheduledSync()
        await phone.app.remoteSync.syncNow()
        #expect(phone.publishedWeek == next)
        #expect(WeeklyPublishStore(defaults: phone.defaults).emailSentWeek() == next)
        await phone.publish(sundayNight)

        expectNoDuplicates()
        #expect(garmin.createdCount == 7)
        #expect(cloud.weeklyEmailCalls == 1)
        #expect(phone.closings(week: 1) == 1)
        #expect(phone.app.closedWeekSend == .none)
    }

    @Test func bothClosingAtOnceSendEachWorkoutOnce() async throws {
        let (phone, pad) = try await pair()
        garmin.onCreate = { try? await Task.sleep(for: .milliseconds(5)) }

        async let first: Void = phone.publish(sundayNight)
        async let second: Void = pad.publish(sundayNight)
        _ = await (first, second)
        await phone.app.remoteSync.syncNow()
        await pad.app.remoteSync.syncNow()
        await phone.publish(sundayNight)
        await pad.publish(sundayNight)

        expectNoDuplicates()
        #expect(garmin.createdCount == 7)
        #expect(cloud.weeklyEmails.count == 1)
        #expect(phone.records == pad.records)
        #expect(phone.publishedWeek == next && pad.publishedWeek == next)
        #expect(phone.closings(week: 1) == 1 && pad.closings(week: 1) == 1)
    }

    @Test func crashInTheMiddleIsFinishedByTheOtherDeviceWithoutDuplicates() async throws {
        let (phone, pad) = try await pair()
        garmin.onCreate = { [garmin, cloud] in if garmin.createdCount == 2 { cloud.isOffline = true } }
        garmin.diesAfterCreating = 3

        await phone.publish(sundayNight)

        #expect(garmin.scheduled.count == 3)
        #expect(cloud.lease?.holder == phone.holder)
        cloud.isOffline = false
        garmin.diesAfterCreating = nil
        garmin.onCreate = {}

        await pad.publish(sundayNight)
        #expect(garmin.scheduled.count == 3)

        cloud.clock.addTimeInterval(TimeInterval(GarminSendConstants.ttlSeconds + 1))
        await pad.publish(sundayNight)

        expectNoDuplicates()
        #expect(pad.records.values.allSatisfy { !$0.isOutsideApp })
        #expect(cloud.lease == nil)

        await phone.app.remoteSync.syncNow()
        await phone.publish(sundayNight)
        await pad.app.remoteSync.syncNow()
        await pad.publish(sundayNight)

        expectNoDuplicates()
        #expect(garmin.deleted.isEmpty)
        #expect(cloud.weeklyEmails.count == 1)
    }

    @Test func lostResponseIsReconciledByTheSameDevice() async throws {
        let (phone, _) = try await pair()
        garmin.diesAfterCreating = 2
        await phone.publish(sundayNight)
        garmin.diesAfterCreating = nil

        await phone.publish(sundayNight)

        expectNoDuplicates()
        #expect(phone.records.count == 7)
    }

    @Test func offlineSendsNothingAndTheNextRunDelivers() async throws {
        let (_, pad) = try await pair()
        cloud.isOffline = true

        await pad.publish(sundayNight)

        #expect(garmin.scheduled.isEmpty)
        #expect(pad.publishedWeek == monday)

        cloud.isOffline = false
        await pad.publish(sundayNight)

        expectNoDuplicates()
        #expect(cloud.weeklyEmails.count == 1)
    }

    @Test func withoutSyncAfterTheReservationNothingIsCreated() async throws {
        let (phone, _) = try await pair()
        cloud.refusesPushAfterLease = true

        await phone.publish(sundayNight)

        #expect(garmin.scheduled.isEmpty)
        #expect(phone.records.isEmpty)
    }

    @Test func oldServerKeepsTheSendOnTheIPhone() async throws {
        let (phone, pad) = try await pair()
        cloud.hasLeaseRoute = false

        await pad.publish(sundayNight)
        #expect(garmin.scheduled.isEmpty)
        #expect(cloud.weeklyEmailCalls == 0)
        #expect(pad.publishedWeek == monday)
        #expect(!pad.app.trainer.garminSends.sendsFromThisDevice)

        await phone.publish(sundayNight)
        expectNoDuplicates()
        #expect(phone.publishedWeek == next)
    }

    @Test func withoutAnAccountOnlyTheIPhoneSends() async throws {
        let phone = try await device(phone: true, hasAccount: false)
        let pad = try await device(phone: false, hasAccount: false)

        await pad.publish(sundayNight)
        #expect(garmin.scheduled.isEmpty)
        await phone.publish(sundayNight)

        expectNoDuplicates()
        #expect(cloud.leaseCalls.isEmpty)
    }

    @Test func iPadWithoutGarminLeavesTheWatchToTheIPhone() async throws {
        let (phone, pad) = try await pair(padHasGarmin: false)

        await pad.publish(sundayNight)

        #expect(pad.publishedWeek == next)
        #expect(garmin.scheduled.isEmpty)
        #expect(cloud.weeklyEmails.count == 1)
        #expect(pad.app.closedWeekSend == .watchPending)

        await phone.app.remoteSync.syncNow()
        #expect(phone.app.closedWeekSend == .watchPending)
        await phone.publish(sundayNight)

        expectNoDuplicates()
        #expect(phone.app.closedWeekSend == .none)
        #expect(phone.closings(week: 1) == 1)
        #expect(cloud.weeklyEmails.count == 1)
        await pad.app.remoteSync.syncNow()
        #expect(pad.app.closedWeekSend == .none)
    }

    @Test(arguments: [true, false]) func statusSaysWhetherTheWeekOrOnlyWorkoutsAreGoing(closesWeek: Bool) async throws {
        let phone = try await device(phone: true)
        if !closesWeek {
            WeeklyPublishStore(defaults: phone.defaults).markPublished(next)
            WeeklyPublishStore(defaults: phone.defaults).markEmailSent(next)
            phone.app.trainer.reloadPublishedWeek()
        }
        var states: [ClosedWeekSendState] = []
        garmin.onCreate = { states.append(phone.app.closedWeekSend) }

        await phone.publish(sundayNight)

        #expect(!states.isEmpty)
        #expect(states.allSatisfy { $0 == (closesWeek ? .sending : .sendingWorkouts) })
        #expect(phone.app.closedWeekSend == .none)
    }

    @Test func statusLeavesWhenTheAppleWatchSendEnds() async throws {
        let phone = try await device(phone: true)
        phone.app.watchKind = .appleWatch

        phone.app.trainer.isSendingToGarmin = true
        #expect(phone.app.closedWeekSend == .sendingWorkouts)
        phone.app.trainer.isSendingToGarmin = false
        #expect(phone.app.closedWeekSend == .none)
    }

    @Test func reservationHeldByTheOtherDeviceBlocksTheClosing() async throws {
        let (phone, pad) = try await pair()
        cloud.seizeLease(holder: phone.holder, expiresIn: 60)

        await pad.publish(sundayNight)

        #expect(garmin.scheduled.isEmpty)
        #expect(pad.publishedWeek == monday)
        #expect(cloud.lease?.holder == phone.holder)
    }

    @Test func losingTheReservationStopsTheSend() async throws {
        let (phone, pad) = try await pair()
        garmin.onCreate = { [garmin, cloud] in
            guard garmin.createdCount == 1 else { return }
            cloud.clock.addTimeInterval(TimeInterval(GarminSendConstants.ttlSeconds + 1))
            cloud.seizeLease(holder: pad.holder, expiresIn: 60)
        }

        await phone.publish(sundayNight)

        #expect(garmin.createdCount == 1)
        #expect(garmin.workouts.count == 1)
        #expect(cloud.lease?.holder == pad.holder)
        garmin.onCreate = {}
        await pad.publish(sundayNight)
        await phone.publish(sundayNight)
        expectNoDuplicates()
    }

    @Test func longSendRenewsTheReservation() async throws {
        let (phone, pad) = try await pair()
        garmin.onCreate = { [cloud] in cloud.clock.addTimeInterval(50) }

        await phone.publish(sundayNight)

        expectNoDuplicates()
        #expect(cloud.leaseCalls.contains("renova " + phone.holder))
        #expect(!cloud.leaseCalls.contains("pega " + pad.holder))
        #expect(cloud.lease == nil)
    }

    @Test func sameTitleOutsideTheLedgerIsNeitherDuplicatedNorDeleted() async throws {
        let (phone, _) = try await pair()
        await phone.publish(sundayNight)
        let title = try #require(garmin.workouts.first)
        let store = TrainerSendStore(defaults: phone.defaults)
        let key = try #require(phone.records.first { $0.value.workoutId == title.id }?.key)
        store.remove(key: key)

        await phone.app.trainer.autoSend(client: phone.app.garminAccount.client)

        expectNoDuplicates()
        #expect(phone.records[key]?.isOutsideApp == true)
        await phone.app.trainer.deletePlanAndSentWorkouts(client: phone.app.garminAccount.client, appleWatch: false)
        #expect(garmin.workouts.map(\.id) == [title.id])
    }

    @Test func unreadableCalendarSendsNothing() async throws {
        let (phone, _) = try await pair()
        garmin.hidesCalendar = true

        await phone.publish(sundayNight)

        #expect(garmin.scheduled.isEmpty)
        #expect(phone.app.closedWeekSend == .watchPending)
    }

    @Test func confirmedSyncIgnoresAnotherSyncThatStartsRightAfter() async throws {
        let (phone, _) = try await pair()
        let sync = phone.app.remoteSync

        let pending = (0..<8).map { _ in Task { await sync.syncConfirmed() } }
        var confirmations: [RemoteSyncConfirmation] = []
        for task in pending { confirmations.append(await task.value) }

        #expect(confirmations == Array(repeating: .complete, count: 8))
        cloud.isOffline = true
        #expect(await sync.syncConfirmed() == .failed)
    }

    @Test func planChangeEmailGoesOutOnce() async throws {
        let (phone, pad) = try await pair()
        let day = try #require(pad.app.trainer.plan?.workouts.first { $0.day == sunday })
        var edited = day
        edited.totalMeters -= 2_000

        pad.app.trainer.saveWorkoutEdit(day: sunday, edited: edited, swapWith: nil)
        await pad.app.sendPendingPlanChangeEmails()
        await pad.app.remoteSync.syncNow()
        await phone.app.remoteSync.syncNow()
        await phone.app.sendPendingPlanChangeEmails()

        #expect(phone.app.trainer.plan?.workouts.first { $0.day == sunday }?.totalMeters == edited.totalMeters)
        #expect(cloud.planEmails.count == 1)
        #expect(cloud.planEmailCalls == 1)
    }
}
