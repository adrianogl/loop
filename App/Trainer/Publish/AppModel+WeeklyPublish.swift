import Foundation
import Insights
import Metrics
import MFIT
import Reports
import Storage
import SwiftData
import LoopCore

extension AppModel {
    private typealias C = WeeklyPublishConstants

    func endWeek(_ proposal: TrainerAdjustProposal) async {
        guard await trainer.endWeek(proposal) else { return }
        Task {
            await publishWeekIfDue(endedByHand: true)
            await refreshClosing(trainer.lastClosedStart)
        }
    }

    func publishWeekIfDue(now: Date = .now, endedByHand: Bool = false) async {
        guard autoSyncEnabled || endedByHand, trainer.garminSends.sendsFromThisDevice, historyComplete, !isPublishingWeek else { return }
        isPublishingWeek = true
        defer {
            isPublishingWeek = false
            refreshClosedWeekSend()
        }
        let store = WeeklyPublishStore(defaults: trainer.defaults)
        let today = Day.today(now: now)
        var published: (decision: WeeklyPublishDecision, report: WeeklyReport?)?
        if publishDecision(now: now, store: store) != nil {
            isSendingClosedWeek = true
            refreshClosedWeekSend()
            defer { isSendingClosedWeek = false }
            await CrossingMapStore.refreshBeforeClose(container: container)
            let outcome = await trainer.garminSends.run(waitsForOtherDevice: endedByHand) { session -> (decision: WeeklyPublishDecision, report: WeeklyReport?)? in
                await trainer.reloadForPublish()
                guard let decision = publishDecision(now: now, store: store) else { return nil }
                return (decision, await publish(decision, now: now, store: store, session: session))
            }
            if case .phoneOnly = outcome { return }
            published = outcome.value ?? nil
            guard !Task.isCancelled else { return }
            if let published, let report = published.report { await recordClosing(published.decision, report: report, now: now) }
        }
        if sendsGarmin, trainer.hasWatchWork() { await trainer.autoSend(client: garminAccount.client, cleans: false) }
        guard !Task.isCancelled else { return }
        if let requeued = WeeklyPublishStore.requeued(
            published: store.publishedWeek(), pending: store.pendingEmail(), sent: store.emailSentWeek(), today: today, now: now
        ) {
            store.savePending(requeued)
        }
        startWeeklyEmail(store: store, today: today, report: published?.report)
        await sendPendingPlanChangeEmails()
        guard !Task.isCancelled, sendsGarmin, let client = garminAccount.client, published != nil || trainer.hasOrphansToRemove() else { return }
        await trainer.cleanGarmin(client: client)
    }

    private func publishDecision(now: Date, store: WeeklyPublishStore) -> WeeklyPublishDecision? {
        let clock = Calendar.current.dateComponents([.hour, .minute], from: now)
        return WeeklyPublishRule.decide(
            today: Day.today(now: now), hour: clock.hour ?? 0, minute: clock.minute ?? 0, published: store.publishedWeek(),
            runDone: { runDone(on: $0) },
            lastRun: { WeeklyPublishRule.lastRun(plan: activePlan, closed: $0) }, publishMinutes: store.publishMinutes,
            endedByHand: { activePlan?.isEndedByHand(week: $0.mainISOWeekStart) == true }
        )
    }

    func cancelSundayReport() async {
        await NoticeInboxScheduler.standard.cancel(id: WeeklyReportConstants.notificationId)
    }

    private func publish(_ decision: WeeklyPublishDecision, now: Date, store: WeeklyPublishStore, session: GarminSendSession) async -> WeeklyReport? {
        await trainer.settleAutoAdjust()
        _ = await trainer.closeWeek(decision.closedStart)
        guard !Task.isCancelled else { return nil }
        let report = await closedReport(decision.closedStart)
        guard !Task.isCancelled else { return nil }
        if let planned = report.plannedKm { store.cachePlanned(week: decision.closedStart, km: planned) }
        guard await session.canContinue() else { return nil }
        store.markPublished(decision.nextStart)
        session.markChanged()
        trainer.reloadPublishedWeek()
        if WeeklyEmailPreference(defaults: trainer.defaults).isEnabled {
            store.savePending(WeeklyPendingEmail(
                week: decision.nextStart.iso, closed: decision.closedStart.iso, trigger: decision.trigger, publishedAt: now
            ))
        }
        remoteSync.scheduleSync()
        if sendsGarmin, let client = garminAccount.client { await trainer.autoSend(client: client, session: session, cleans: false) }
        let watch = watchSummary(next: decision.nextStart)
        let count = watch?.count ?? 0
        let nextIndex = activePlan?.week(displayedFrom: decision.nextStart)?.number
        guard NotificationPreferences(defaults: trainer.defaults).isEnabled(.weekOnWatch) else { return report }
        await NoticeInboxScheduler.standard.schedule(
            id: C.noticeIdPrefix + decision.nextStart.iso,
            title: WeeklyPublishText.noticeTitle(index: nextIndex, count: count),
            text: WeeklyPublishText.noticeBody(
                count: count, first: decision.nextStart, last: watch?.to ?? decision.nextStart.adding(days: C.lastDayOffset),
                closedIndex: activePlan?.week(displayedFrom: decision.closedStart)?.number,
                doneKm: report.doneKm, plannedKm: report.plannedKm, email: store.pendingEmail() != nil && account.token != nil,
                hasPartial: activePlan != nil && trainer.cyclePartial(decision.closedStart) != nil
            ),
            link: C.noticeLink, at: QuietHours.deliveryDate(now: now, calendar: .current)
        )
        return report
    }

    func emailBody(_ pending: WeeklyPendingEmail, closed: Day, next: Day, report weekReport: WeeklyReport, text: String?) async -> Data? {
        WeeklyEmailBuilder.encode(WeeklyEmailBuilder.payload(await closingInput(pending, closed: closed, next: next, report: weekReport, text: text)))
    }

    func closingInput(
        _ pending: WeeklyPendingEmail, closed: Day, next: Day, report weekReport: WeeklyReport, text: String?, plannedStrength planned: [WeeklyStrengthPlanned]? = nil
    ) async -> WeeklyPublishInput {
        let plan = activePlan
        let workouts = plan == nil ? [] : trainer.shownPlan?.workouts ?? []
        let closedWeek = plan?.week(displayedFrom: closed)
        let nextWeek = plan?.week(displayedFrom: next)
        let version = closedWeek.flatMap { week in plan?.versions.last { $0.trigger == .weekEnded(week.index) } }
        let reason = WeeklyEmailBuilder.reason(version)
        let facts = await Self.closedFacts(container: container, start: closed)
        let publishedOn = Day.today(now: pending.publishedAt)
        let runsUntil = plan?.isEndedByHand(week: closed.mainISOWeekStart) == true ? next : publishedOn
        let strengthDays = WeeklyEmailClosedBuilder.strengthDays(
            planned: planned ?? plannedStrength(closed), done: facts.strength, publishedOn: publishedOn
        )
        let runs = WeeklyEmailNextBuilder.runs(
            workouts, from: next, thresholdHeartRate: trainer.thresholdHeartRate, maxHeartRate: trainer.maxHeartRate
        )
        let strength = WeeklyEmailNextBuilder.sessions(nextStrength(next))
        let review = Self.weeklyReview(
            weekReport, plan: plan, workouts: workouts, closed: closed, next: next, runs: facts.runs, strengthDays: strengthDays,
            recovery: facts.recovery, publishedOn: runsUntil, reason: reason
        )
        return WeeklyPublishInput(
            closedStart: closed, nextStart: next, trigger: pending.trigger, publishedAt: pending.publishedAt,
            report: weekReport, closedIndex: closedWeek?.number, planWeeks: plan?.weekCount,
            closedDays: WeeklyEmailClosedBuilder.days(weekReport, workouts: workouts.filter { $0.day.weekStart == closed }, runs: facts.runs, publishedOn: runsUntil),
            strengthDays: strengthDays,
            analysis: WeeklyEmailBuilder.sections(
                TrainerCyclePartialText.sections(WeeklyReview.sections(review), partial: plan == nil ? nil : trainer.cyclePartial(closed)), text: text
            ),
            nextWeek: WeeklyEmailBuilder.weekInfo(nextWeek), reason: reason,
            runs: runs, restDays: WeeklyEmailNextBuilder.restDays(from: next, runs: runs, strength: strength), strength: strength,
            watch: watchSummary(next: next),
            weekScore: await closedWeekScore(closed)
        )
    }

    func closedWeekReview(_ closed: Day, report: WeeklyReport? = nil) async -> WeeklyReviewInput? {
        let report = if let report { report } else { await closedReport(closed) }
        guard !Task.isCancelled else { return nil }
        let next = closed.adding(days: C.daysPerWeek)
        let facts = await Self.closedFacts(container: container, start: closed)
        let publishedOn = min(Day.today(), closed.adding(days: C.lastDayOffset))
        let plan = activePlan
        let runsUntil = plan?.isEndedByHand(week: closed.mainISOWeekStart) == true ? next : publishedOn
        return Self.weeklyReview(
            report, plan: plan, workouts: plan == nil ? [] : trainer.shownPlan?.workouts ?? [], closed: closed, next: next,
            runs: facts.runs,
            strengthDays: WeeklyEmailClosedBuilder.strengthDays(planned: plannedStrength(closed), done: facts.strength, publishedOn: publishedOn),
            recovery: facts.recovery, publishedOn: runsUntil, reason: nil
        )
    }

    private static func weeklyReview(
        _ report: WeeklyReport, plan: TrainerPlan?, workouts: [TrainerWorkout], closed: Day, next: Day, runs: [WeeklyClosedRun],
        strengthDays: [WeeklyEmailStrengthDay], recovery: WeeklyReviewRecovery, publishedOn: Day, reason: String?
    ) -> WeeklyReviewInput {
        let nextWeek = plan?.week(displayedFrom: next)
        return WeeklyReviewInput(
            doneKm: report.doneKm, plannedKm: report.plannedKm, runs: report.runs, plannedRuns: report.runCount?.planned,
            days: WeeklyEmailClosedBuilder.reviewDays(report, runs: runs, publishedOn: publishedOn), strength: WeeklyEmailClosedBuilder.strengthCount(strengthDays),
            recovery: recovery,
            next: WeeklyReviewNext(
                index: nextWeek?.number, total: plan?.weekCount, reason: reason, plannedKm: nextWeek.map { $0.plannedMeters / C.metersPerKilometer },
                longBefore: longTitle(workouts, start: closed), longAfter: longTitle(workouts, start: next)
            )
        )
    }

    private func closedWeekScore(_ start: Day) async -> WeeklyEmailWeekScore? {
        await gamification.refresh(trainer: trainer, container: container)
        return WeeklyEmailBuilder.weekScore(gamification.weekScore(displayedFrom: start))
    }

    var sendsGarmin: Bool {
        watchKind == .garmin && garminAccount.client != nil
    }

    var activePlan: TrainerPlan? {
        trainer.plan?.endedOn == nil ? trainer.plan : nil
    }

    private func watchSummary(next: Day) -> WeeklyPublishWatch? {
        guard sendsGarmin else { return nil }
        let end = next.adding(days: C.lastDayOffset)
        let records = TrainerSendStore(defaults: trainer.defaults).records().values.filter { record in
            Day(iso: record.day).map { $0 >= next && $0 <= end } ?? false
        }
        let days = records.compactMap { Day(iso: $0.day) }
        let runs = records.filter { $0.kind == .run }.count
        return WeeklyPublishWatch(
            count: records.count, runs: runs, strength: records.count - runs, from: next, to: TrainerSendWindow.shownLast(weekStart: next, days: days)
        )
    }

    private func runDone(on day: Day) -> Bool {
        let plan = activePlan
        return WeeklyPublishRule.runDone(
            planned: plan?.workouts.first { $0.day == day }?.kind, hasRunPlan: plan != nil,
            runMeters: Self.runMeters(container: container, day: day)
        )
    }

    func closedReport(_ start: Day) async -> WeeklyReport {
        let model = TodayModel(container: container, today: start.adding(days: C.lastDayOffset))
        await model.load()
        await model.loadPlanned(client: garminAccount.client)
        await model.loadPlannedHistory(client: garminAccount.client, plan: trainer.sentPlanKilometers, defaults: trainer.defaults)
        return model.currentWeekReport(trainer: trainer.activeWorkouts)
    }

    private func nextStrength(_ start: Day) -> [WeeklyNextSession] {
        let program = StrengthProgramStore(url: scope.strengthProgramURL).load().program
        var result: [WeeklyNextSession] = []
        for offset in 0...C.lastDayOffset {
            let day = start.adding(days: offset)
            for session in trainer.trainerSessions(on: day) {
                let workout = trainer.strengthWorkout(sessionId: session.id, day: day)
                result.append(WeeklyNextSession(
                    day: day, source: .trainer, title: TrainerStrengthText.focusName(session.group), minutes: workout?.minutes ?? session.minutes,
                    exercises: WeeklyEmailNextBuilder.trainerExercises(workout?.exercises ?? [])
                ))
            }
            guard !trainer.replacesMFIT(on: day) else { continue }
            for workout in StrengthSchedule().workouts(program, from: day, through: day) {
                result.append(WeeklyNextSession(
                    day: day, source: .mfit, title: workout.title, minutes: nil, exercises: WeeklyEmailNextBuilder.mfitExercises(workout.blocks)
                ))
            }
        }
        return result
    }

    private func plannedStrength(_ start: Day) -> [WeeklyStrengthPlanned] {
        let program = StrengthProgramStore(url: scope.strengthProgramURL).load().program
        var result: [WeeklyStrengthPlanned] = []
        for offset in 0...C.lastDayOffset {
            let day = start.adding(days: offset)
            result += trainer.trainerSessions(on: day).map { WeeklyStrengthPlanned(day: day, source: .trainer, title: WeeklyEmailText.trainerTitle($0)) }
            guard !trainer.replacesMFIT(on: day) else { continue }
            result += StrengthSchedule().workouts(program, from: day, through: day).map { WeeklyStrengthPlanned(day: day, source: .mfit, title: $0.title) }
        }
        return result
    }

    private static func longTitle(_ workouts: [TrainerWorkout], start: Day) -> String? {
        workouts.first { $0.kind == .long && $0.day.weekStart == start }?.title
    }

    nonisolated private static func localDay(_ record: ActivityRecord) -> Day? {
        Day(iso: record.localDay ?? Day.today(now: record.start).iso)
    }

    nonisolated private static func inWeek(_ record: ActivityRecord, start: Day) -> Day? {
        guard let day = localDay(record), day >= start, day <= start.adding(days: C.lastDayOffset) else { return nil }
        return day
    }

    nonisolated private static func closedRuns(_ records: [ActivityRecord], start: Day, races: RaceIndex) -> [WeeklyClosedRun] {
        records.filter { ActivityTypeKey.isRun($0.typeKey) }.compactMap { record in
            guard let day = inWeek(record, start: start) else { return nil }
            return WeeklyClosedRun(
                day: day, kilometers: (record.distance ?? 0) / C.metersPerKilometer, paceSeconds: LastRunBuilder.paceSeconds(record),
                heartRate: LastRunBuilder.heartRate(record).map { Int($0.rounded()) }, score: races.countedScore(record)
            )
        }
    }

    nonisolated private static func strengthActivities(_ records: [ActivityRecord], start: Day) -> [WeeklyStrengthActivity] {
        records.filter { ActivityTypeKey.isStrength($0.typeKey) }.compactMap { record in
            inWeek(record, start: start).map {
                WeeklyStrengthActivity(day: $0, seconds: record.duration ?? record.movingDuration, heartRate: record.averageHR.map { Int($0.rounded()) })
            }
        }
    }

    private static func closedFacts(container: ModelContainer, start: Day) async -> WeeklyClosedFacts {
        await Task.detached(priority: .userInitiated) {
            let records = activities(container: container, from: start.adding(days: -C.loadDays), days: C.loadDays + C.daysPerWeek + 1)
            let races = (try? raceIndex(in: ModelContext(container), withStrategies: false)) ?? RaceIndex()
            return WeeklyClosedFacts(
                runs: closedRuns(records, start: start, races: races), strength: strengthActivities(records, start: start),
                recovery: recovery(container: container, records: records, start: start)
            )
        }.value
    }

    nonisolated private static func recovery(container: ModelContainer, records: [ActivityRecord], start: Day) -> WeeklyReviewRecovery {
        let context = ModelContext(container)
        let first = start.iso
        let last = start.adding(days: C.lastDayOffset).iso
        let descriptor = FetchDescriptor<DailyRecord>(predicate: #Predicate { $0.day >= first && $0.day <= last }, sortBy: [SortDescriptor(\.day)])
        let daily = (try? context.fetch(descriptor)) ?? []
        let range = daily.last { $0.hrvBalancedLow != nil && $0.hrvBalancedUpper != nil }.flatMap { record -> ClosedRange<Double>? in
            guard let low = record.hrvBalancedLow, let high = record.hrvBalancedUpper, low <= high else { return nil }
            return low...high
        }
        let sunday = start.adding(days: C.lastDayOffset)
        let load = ReportBuilder(context: context, today: sunday).dailyLoad(records)
        func sum(_ first: Day) -> Double? {
            let total = (0...C.lastDayOffset).reduce(0.0) { $0 + (load[first.adding(days: $1)] ?? 0) }
            return total > 0 ? total : nil
        }
        return WeeklyReviewRecovery(
            readiness: daily.compactMap(\.readinessScore), hrv: daily.compactMap(\.hrvLastNight), hrvRange: range,
            sleepSeconds: daily.compactMap(\.sleepSeconds), load: sum(start), previousLoad: sum(start.adding(days: -C.daysPerWeek)),
            acuteChronic: acuteChronicRatio(dailyLoad: load, on: sunday)
        )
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
}
