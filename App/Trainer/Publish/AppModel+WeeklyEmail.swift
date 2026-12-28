import Foundation
import LoopCore
import Reports
import UIKit

extension AppModel {
    private typealias C = WeeklyPublishConstants

    func startWeeklyEmail(store: WeeklyPublishStore, today: Day, report: WeeklyReport? = nil) {
        guard weeklyEmailTask == nil else { return }
        let background = UIApplication.shared.beginBackgroundTask { [weak self] in
            MainActor.assumeIsolated { self?.weeklyEmailTask?.cancel() }
        }
        weeklyEmailTask = Task {
            await sendPendingWeeklyEmail(store: store, today: today, report: report)
            weeklyEmailTask = nil
            refreshClosedWeekSend()
            if !Task.isCancelled { Task { await self.writeClosedWeek() } }
            UIApplication.shared.endBackgroundTask(background)
        }
    }

    func finishWeeklyEmail() async {
        await weeklyEmailTask?.value
    }

    private func sendPendingWeeklyEmail(store: WeeklyPublishStore, today: Day, report: WeeklyReport?) async {
        guard var pending = store.pendingEmail() else { return }
        guard WeeklyPublishStore.keepsPending(pending, today: today) else {
            store.clearPending()
            return
        }
        guard WeeklyEmailPreference(defaults: trainer.defaults).isEnabled else { return }
        guard let token = account.token, !store.isEmailPaused(token: token) else { return }
        if pending.body == nil {
            guard let closed = Day(iso: pending.closed), let next = Day(iso: pending.week) else { return }
            let weekReport = if let report, report.start == closed { report } else { await closedReport(closed) }
            guard !Task.isCancelled else { return }
            let tries = pending.textTries ?? 0
            pending.textTries = tries + 1
            store.savePending(pending)
            let text = await weekEmailText(closed, report: weekReport, waits: tries < C.maxTextTries)
            guard !Task.isCancelled, let body = await emailBody(pending, closed: closed, next: next, report: weekReport, text: text.text) else { return }
            guard !Task.isCancelled, !pages.isClosed, store.pendingEmail()?.week == pending.week else { return }
            pending.body = body
            if !text.canRetry { store.savePending(pending) }
        }
        guard let body = pending.body else { return }
        let response = await WeeklyEmailClient(baseURL: remoteBaseURL, token: token, transport: transport).send(body)
        guard !pages.isClosed else { return }
        switch WeeklyEmailBuilder.outcome(status: response.status, body: response.body) {
        case .retry:
            return
        case .unauthorized:
            store.pauseEmail(token: token)
        case .drop:
            store.clearPending()
        case .done:
            store.clearPending()
            store.setEmailUnverified(false)
            if let week = Day(iso: pending.week) { store.markEmailSent(week) }
            remoteSync.scheduleSync()
        case .unverified:
            store.setEmailUnverified(true)
        case .disabled:
            return
        }
    }

    private func weekEmailText(_ closed: Day, report: WeeklyReport, waits: Bool) async -> (text: String?, canRetry: Bool) {
        guard let source = await weekSource(closed, report: report), !Task.isCancelled else { return (nil, false) }
        let page = await pages.request(source, within: waits ? weekTextWait : 0)
        if let text = page.flatMap(WeeklyEmailBuilder.coachText) { return (text, false) }
        return (nil, waits && pages.canRetry(source))
    }

    private var weekTextWait: TimeInterval {
        guard !pages.isActive() else { return weekTextWaits.active }
        let system = UIApplication.shared.backgroundTimeRemaining
        let refresh = backgroundDeadline?.timeIntervalSinceNow ?? system
        return min(weekTextWaits.background, min(system, refresh) - C.emailSendReserve)
    }
}
