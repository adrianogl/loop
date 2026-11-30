import Foundation
import Insights
import MFIT
import Storage
import SwiftData
import TrainingCore

extension AppModel {
    private typealias C = WeeklyPublishConstants
    private static var isPublishingWeek = false

    func publishWeekIfDue(now: Date = .now) async {
        guard autoSyncEnabled, StrengthPlanEndNotifier.runsOnPhone, !Self.isPublishingWeek else { return }
        Self.isPublishingWeek = true
        defer { Self.isPublishingWeek = false }
        let store = WeeklyPublishStore(defaults: trainer.defaults)
        let today = Day.today(now: now)
        let decision = WeeklyPublishRule.decide(
            today: today, hour: Calendar.current.component(.hour, from: now), published: store.publishedWeek(),
            longDone: { [self] in longDone(on: $0) }
        )
        var report: WeeklyReport?
        if let decision {
            report = await publish(decision, now: now, store: store)
            guard !Task.isCancelled else { return }
        }
        if let requeued = WeeklyPublishStore.requeued(
            published: store.publishedWeek(), pending: store.pendingEmail(), sent: store.emailSentWeek(), today: today, now: now
        ) {
            store.savePending(requeued)
        }
        await sendPendingWeeklyEmail(store: store, today: today, report: report)
    }

    func cancelSundayReport() async {
        await NoticeInboxScheduler.standard.cancel(id: WeeklyReportConstants.notificationId)
    }

    private func publish(_ decision: WeeklyPublishDecision, now: Date, store: WeeklyPublishStore) async -> WeeklyReport? {
        await trainer.settleAutoAdjust()
        _ = await trainer.closeWeek(decision.closedStart)
        guard !Task.isCancelled else { return nil }
        let report = await closedReport(decision.closedStart)
        guard !Task.isCancelled else { return nil }
        if let planned = report.plannedKm { store.cachePlanned(week: decision.closedStart, km: planned) }
        store.markPublished(decision.nextStart)
        if WeeklyEmailPreference(defaults: trainer.defaults).isEnabled {
            store.savePending(WeeklyPendingEmail(
                week: decision.nextStart.iso, closed: decision.closedStart.iso, trigger: decision.trigger, publishedAt: now
            ))
        }
        remoteSync.scheduleSync()
        if sendsGarmin { await trainer.autoSend(client: garminAccount.client) }
        let watch = watchSummary(next: decision.nextStart)
        let count = watch?.count ?? 0
        let nextIndex = activePlan?.weeks.first { $0.start == decision.nextStart }?.index
        await NoticeInboxScheduler.standard.schedule(
            id: C.noticeIdPrefix + decision.nextStart.iso,
            title: WeeklyPublishText.noticeTitle(index: nextIndex, count: count),
            text: WeeklyPublishText.noticeBody(
                count: count, sunday: watch.map { $0.to == decision.nextStart.adding(days: C.sundayOffset) } ?? false,
                closedIndex: activePlan?.weeks.first { $0.start == decision.closedStart }?.index,
                doneKm: report.doneKm, plannedKm: report.plannedKm, email: store.pendingEmail() != nil && account.token != nil
            ),
            link: C.noticeLink, at: QuietHours.deliveryDate(now: now, calendar: .current)
        )
        return report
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
            guard let body = await emailBody(pending, report: report) else { return }
            pending.body = body
            store.savePending(pending)
        }
        guard let body = pending.body else { return }
        let response = await WeeklyEmailClient(baseURL: remoteBaseURL, token: token, transport: transport).send(body)
        let outcome = WeeklyEmailBuilder.outcome(status: response.status, body: response.body)
        switch outcome {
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
        case .unverified:
            store.setEmailUnverified(true)
        case .disabled:
            return
        }
    }

    private func emailBody(_ pending: WeeklyPendingEmail, report: WeeklyReport?) async -> Data? {
        guard let closed = Day(iso: pending.closed), let next = Day(iso: pending.week) else { return nil }
        let weekReport: WeeklyReport
        if let report, report.start == closed {
            weekReport = report
        } else {
            weekReport = await closedReport(closed)
        }
        guard !Task.isCancelled else { return nil }
        let plan = activePlan
        let closedIndex = plan?.weeks.first { $0.start == closed }?.index
        let version = closedIndex.flatMap { index in plan?.versions.last { $0.trigger == .weekEnded(index) } }
        let input = WeeklyPublishInput(
            closedStart: closed, nextStart: next, trigger: pending.trigger, publishedAt: pending.publishedAt,
            report: weekReport, closedIndex: closedIndex, strengthDone: Self.strengthCount(container: container, start: closed),
            nextWeek: WeeklyEmailBuilder.weekInfo(plan?.weeks.first { $0.start == next }), reason: WeeklyEmailBuilder.reason(version),
            runs: WeeklyEmailBuilder.runs(plan?.workouts ?? [], from: next), strength: nextStrength(next), watch: watchSummary(next: next)
        )
        return WeeklyEmailBuilder.encode(WeeklyEmailBuilder.payload(input))
    }

    private var sendsGarmin: Bool {
        watchKind == .garmin && garminAccount.client != nil
    }

    private var activePlan: TrainerPlan? {
        trainer.plan?.endedOn == nil ? trainer.plan : nil
    }

    private func watchSummary(next: Day) -> WeeklyPublishWatch? {
        guard sendsGarmin else { return nil }
        let end = next.adding(days: C.sundayOffset)
        let days = TrainerSendStore(defaults: trainer.defaults).records().values.compactMap { Day(iso: $0.day) }.filter { $0 >= next && $0 <= end }
        return WeeklyPublishWatch(count: days.count, from: next, to: TrainerSendWindow.shownLast(weekStart: next, days: days))
    }

    private func longDone(on saturday: Day) -> Bool {
        let plan = activePlan
        return WeeklyPublishRule.longDone(
            planned: plan?.workouts.first { $0.day == saturday }?.kind, hasRunPlan: plan != nil,
            runMeters: Self.runMeters(container: container, day: saturday)
        )
    }

    private func closedReport(_ start: Day) async -> WeeklyReport {
        let model = TodayModel(container: container, today: start.adding(days: C.sundayOffset))
        await model.load()
        await model.loadPlanned(client: garminAccount.client)
        await model.loadPlannedHistory(client: garminAccount.client, plan: trainer.sentPlanKilometers, defaults: trainer.defaults)
        return model.currentWeekReport(trainer: trainer.activeWorkouts)
    }

    private func nextStrength(_ start: Day) -> [Day: [String]] {
        let program = StrengthProgramStore().load().program
        var result: [Day: [String]] = [:]
        for offset in 0...C.sundayOffset {
            let day = start.adding(days: offset)
            var tags = trainer.trainerSessions(on: day).map { TrainerStrengthText.focusName($0.group) }
            if !trainer.replacesMFIT(on: day), !StrengthSchedule().workouts(program, from: day, through: day).isEmpty {
                tags.append(WeeklyPublishText.mfitTag)
            }
            if !tags.isEmpty { result[day] = tags }
        }
        return result
    }

    nonisolated private static func activities(container: ModelContainer, from first: Day, days: Int) -> [ActivityRecord] {
        let lower = first.chartDate
        let upper = first.adding(days: days).chartDate
        let descriptor = FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.start >= lower && $0.start < upper })
        return (try? ModelContext(container).fetch(descriptor)) ?? []
    }

    nonisolated private static func runMeters(container: ModelContainer, day: Day) -> [Double] {
        activities(container: container, from: day.adding(days: -1), days: 3)
            .filter { ActivityTypeKey.isRun($0.typeKey) && ($0.localDay ?? Day.today(now: $0.start).iso) == day.iso }
            .map { $0.distance ?? 0 }
    }

    nonisolated private static func strengthCount(container: ModelContainer, start: Day) -> Int {
        let last = start.adding(days: C.sundayOffset)
        return activities(container: container, from: start.adding(days: -1), days: C.daysPerWeek + 2).filter { record in
            guard ActivityTypeKey.isStrength(record.typeKey), let day = Day(iso: record.localDay ?? Day.today(now: record.start).iso) else { return false }
            return day >= start && day <= last
        }.count
    }
}
