import Foundation
import LoopCore
import Storage
import SwiftData

extension AppModel {
    func installGarminSends(holder: String) {
        let sends = trainer.garminSends
        sends.holder = holder
        sends.lease = { [weak self] in
            guard let self, let token = account.token else { return nil }
            return SendLeaseClient(baseURL: remoteBaseURL, token: token, transport: transport, holder: holder)
        }
        sends.sync = { [weak self] in await self?.remoteSync.syncConfirmed() ?? .failed }
        trainer.lastActivitySync = { [weak self] in self?.lastActivitySync() }
        sends.finished = { [weak self] in self?.refreshClosedWeekSend() }
    }

    private func lastActivitySync() -> Date? {
        let states = (try? ModelContext(container).fetch(FetchDescriptor<SyncState>())) ?? []
        return states.compactMap(\.lastSync).max()
    }

    func refreshClosedWeekSend() {
        let state = currentClosedWeekSend()
        if closedWeekSend != state { closedWeekSend = state }
    }

    private func currentClosedWeekSend() -> ClosedWeekSendState {
        let store = WeeklyPublishStore(defaults: trainer.defaults)
        let week = trainer.currentDay.weekStart
        let published = store.publishedWeek().flatMap { $0.mainISOWeekStart >= week.mainISOWeekStart ? $0 : nil }
        let waitsToPublish = activePlan?.isEndedByHand(week: week.mainISOWeekStart) == true
            && published.map { $0.mainISOWeekStart <= week.mainISOWeekStart } ?? true
        guard published != nil || waitsToPublish else { return .none }
        if isPublishingWeek || trainer.isSendingToGarmin || weeklyEmailTask != nil { return .sending }
        let usesGarmin = watchKind != .appleWatch && TrainerSendStore(defaults: trainer.defaults).settings().auto != nil
        if usesGarmin, waitsToPublish || trainer.hasWatchWork() { return .watchPending }
        return waitsToPublish || isEmailPending(published, store: store) ? .emailPending : .none
    }

    private func isEmailPending(_ published: Day?, store: WeeklyPublishStore) -> Bool {
        guard let published, account.token != nil, WeeklyEmailPreference(defaults: trainer.defaults).isEnabled else { return false }
        return !WeeklyPublishStore.isEmailSent(for: published, sent: store.emailSentWeek())
    }
}
