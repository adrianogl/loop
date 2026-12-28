import Foundation
import GarminAPI
import Insights
import MFIT
import LoopCore

extension TrainerModel {
    var sendWeekStart: Day {
        TrainerSendWindow.weekStart(today: currentDay, published: WeeklyPublishStore(defaults: defaults).publishedWeek())
    }

    var sendLastDay: Day {
        sendWeekStart.adding(days: TrainerSendConstants.weekLastOffset)
    }

    var protectedSendAfter: Day? {
        garminSends.sendsFromThisDevice ? nil : currentDay.weekStart.adding(days: TrainerSendConstants.weekLastOffset)
    }

    var sentPlanKilometers: [Day: Double] {
        guard let plan = shownPlan, plan.endedOn == nil, TrainerSendStore(defaults: defaults).settings().runFromTrainer else { return [:] }
        return plan.plannedMetersByWeek().mapValues { $0 / TrainerSendConstants.metersPerKilometer }
    }

    func sendItems(_ filter: TrainerSendFilter, settings: TrainerSendSettings) -> [TrainerSendItem] {
        let days = (0...max(0, currentDay.days(until: sendLastDay))).map { currentDay.adding(days: $0) }
        var items: [TrainerSendItem] = []
        let prefs = TrainerStrengthPrefsStore().load()
        let threshold = thresholdHeartRate
        let maxHeartRate = maxHeartRate
        let lastRun = lastProcessedRun
        let cache = StrengthProgramStore().load()
        for day in days {
            if filter.kinds.contains(.run), settings.runFromTrainer, !isReplacedDone(day), let workout = plan?.workouts.first(where: { $0.day == day }),
               let item = runSendItem(workout, thresholdHeartRate: threshold, maxHeartRate: maxHeartRate, lastRun: lastRun) {
                items.append(item)
            }
            if filter.kinds.contains(.strength), plan != nil {
                for session in trainerSessions(on: day) {
                    if let item = strengthSendItem(sessionId: session.id, day: day, prefs: prefs, cache: cache) { items.append(item) }
                }
            }
        }
        if filter.kinds.contains(.strength), settings.sendsMFIT, let program = cache.program {
            let last = TrainerSendWindow.mfitLast(programEnd: MFITSendBuilder.end(program, today: currentDay), windowLast: sendLastDay)
            if last >= currentDay {
                let workouts = StrengthSchedule().workouts(program, from: currentDay, through: last)
                items += MFITSendBuilder.items(workouts: workouts, replaced: replacesMFIT, catalogId: MFITSendBuilder.catalogId).map { sourced($0, content: $0.signature, basis: TrainerSendBasis()) }
            }
        }
        return items.enumerated().sorted { ($0.element.day, $0.offset) < ($1.element.day, $1.offset) }.map(\.element)
    }

    func staleSends(_ filter: TrainerSendFilter, items: [TrainerSendItem], store: TrainerSendStore) -> [(key: String, record: TrainerSentRecord)] {
        let records = store.records()
        let stale = TrainerSendBuilder.stale(
            records: records, current: Set(items.map(\.key)), kinds: filter.kinds,
            from: currentDay, through: TrainerSendWindow.staleLast(windowLast: sendLastDay, recordDays: records.values.compactMap { Day(iso: $0.day) })
        )
        let protected = protectedSendAfter
        return records
            .filter { _, record in stale.contains(record) && (Day(iso: record.day).map { TrainerSendWindow.deletable($0, protectedAfter: protected) } ?? true) }
            .map { (key: $0.key, record: $0.value) }.sorted { $0.record.day < $1.record.day }
    }

    func runSendItem(_ workout: TrainerWorkout) -> TrainerSendItem? {
        runSendItem(workout, thresholdHeartRate: thresholdHeartRate, maxHeartRate: maxHeartRate, lastRun: lastProcessedRun)
    }

    private func runSendItem(_ workout: TrainerWorkout, thresholdHeartRate: Int?, maxHeartRate: Int?, lastRun: Date?) -> TrainerSendItem? {
        let course = resolvedCourse(for: workout)
        guard let item = TrainerSendBuilder.runItem(workout, thresholdHeartRate: thresholdHeartRate, maxHeartRate: maxHeartRate, course: course),
              let content = TrainerSendBuilder.runItem(workout, course: course)?.signature else { return nil }
        return sourced(item, content: content, basis: TrainerSendBasis(lastRun: lastRun))
    }

    private func strengthSendItem(sessionId: UUID, day: Day, prefs: TrainerStrengthPrefs, cache: StrengthProgramCache) -> TrainerSendItem? {
        guard let workout = strengthWorkout(sessionId: sessionId, day: day, prefs: prefs, cache: cache),
              let item = TrainerSendBuilder.strengthItem(workout, sessionId: sessionId, day: day) else { return nil }
        let hasReadiness = day == currentDay && history.readiness[day] != nil
        let hasExternal = externalWorkouts.contains { $0.day == day }
        let plain = hasReadiness || hasExternal
            ? strengthWorkout(sessionId: sessionId, day: day, prefs: prefs, cache: cache, usesLocalData: false)
                .flatMap { TrainerSendBuilder.strengthItem($0, sessionId: sessionId, day: day) }
            : item
        let rank = (hasReadiness ? TrainerSendConstants.readinessRank : 0) + (externalLoaded ? TrainerSendConstants.externalRank : 0)
        return sourced(item, content: plain?.signature ?? item.signature, basis: TrainerSendBasis(rank: rank))
    }

    private func sourced(_ item: TrainerSendItem, content: String, basis: TrainerSendBasis) -> TrainerSendItem {
        var item = item
        item.source = TrainerSendSource(content: content, basis: basis, device: garminSends.holder)
        return item
    }

    private func deliver(
        _ items: [TrainerSendItem], stale: [(key: String, record: TrainerSentRecord)], client: GarminAccountClient, session: GarminSendSession, cleans: Bool = true
    ) async -> TrainerSendResult? {
        guard !isSendingToGarmin else { return nil }
        isSendingToGarmin = true
        defer { isSendingToGarmin = false }
        session.markChanged()
        let store = TrainerSendStore(defaults: defaults)
        let sent = store.records()
        for item in items where sent[item.key]?.signature == item.signature && sent[item.key]?.source == nil {
            if let source = item.source { store.fillSource(source, key: item.key) }
        }
        let failure = await prepareSend(items, client: client, store: store, session: session)
        var result = await TrainerSender.send(failure == nil ? items : [], stale: stale, client: client, store: store, session: session)
        if let failure {
            result.failed += failure.failed
            result.firstError = result.firstError ?? failure.firstError
        }
        store.saveLastResult(result)
        await refreshChangeWatch()
        await checkWatchPending()
        if cleans { await cleanGarmin(client: client, store: store, session: session) }
        return result
    }

    private func prepareSend(
        _ items: [TrainerSendItem], client: GarminAccountClient, store: TrainerSendStore, session: GarminSendSession
    ) async -> TrainerSendResult? {
        let pending = pendingItems(items, records: store.records())
        guard let first = pending.map(\.day).min(), let last = pending.map(\.day).max() else { return nil }
        let calendar: [ScheduledWorkoutRef]
        do {
            calendar = try await PlannedWorkouts.scheduledWorkouts(client: client, from: first, through: last)
        } catch {
            guard session.mode == .reserved else { return nil }
            return TrainerSendResult(failed: pending.count, firstError: TrainerSendText.errorReason(error))
        }
        guard await session.canContinue() else { return TrainerSendResult() }
        TrainerSendReconciler.reconcile(pending, calendar: calendar, store: store)
        let creating = pendingItems(pending, records: store.records())
        store.begin(Dictionary(uniqueKeysWithValues: creating.map { item in
            (item.key, TrainerSendAttempt(
                day: item.day.iso, title: item.title, signature: item.signature, kind: item.kind, startedAt: .now,
                existing: TrainerSendReconciler.matches(day: item.day.iso, title: item.title, calendar: calendar), source: item.source
            ))
        }))
        guard !creating.isEmpty, !(await session.save()) else { return nil }
        store.cancelAttempts(creating.map(\.key))
        return TrainerSendResult(failed: creating.count, firstError: TrainerSendText.syncFailed)
    }

    private func pendingItems(_ items: [TrainerSendItem], records: [String: TrainerSentRecord]) -> [TrainerSendItem] {
        items.filter { TrainerSendBuilder.status($0, records: records) != .current }
    }

    func sendToAppleWatch(_ items: [TrainerSendItem], stale: [(key: String, record: TrainerSentRecord)]) async -> TrainerSendResult? {
        guard !isSendingToGarmin else { return nil }
        isSendingToGarmin = true
        defer { isSendingToGarmin = false }
        return await AppleWorkoutSender.send(items, stale: stale, store: TrainerSendStore(defaults: defaults))
    }

    func cleanGarmin(client: GarminAccountClient) async {
        guard garminSends.sendsFromThisDevice, garminSends.hasTimeToClean else { return }
        _ = await garminSends.run { session in
            reloadForSend()
            session.markChanged()
            await cleanGarmin(client: client, store: TrainerSendStore(defaults: defaults), session: session)
        }
    }

    private func cleanGarmin(client: GarminAccountClient, store: TrainerSendStore, session: GarminSendSession) async {
        for id in store.orphans() {
            guard garminSends.hasTimeToClean, await session.canContinue() else { return }
            do {
                try await GarminPlannedUpload.delete(client: client, workoutId: id)
                store.clearOrphan(id)
                orphanFailures[id] = nil
            } catch {
                orphanFailures[id] = .now
            }
        }
        let last = currentDay.adding(days: TrainerSendConstants.legacyCleanupDays)
        guard let scheduled = try? await PlannedWorkouts.scheduledWorkouts(client: client, from: currentDay, through: last) else { return }
        let keys = Dictionary(store.records().map { ($0.value.workoutId, $0.key) }, uniquingKeysWith: { first, _ in first })
        for item in scheduled where item.title.hasPrefix(TrainerSendConstants.legacyNamePrefix) {
            guard garminSends.hasTimeToClean, await session.canContinue() else { return }
            guard (try? await GarminPlannedUpload.delete(client: client, workoutId: item.workoutId)) != nil else { continue }
            guard await session.canContinue() else { return }
            if let key = keys[item.workoutId] { store.remove(key: key) }
        }
    }

    func missingOnGarmin(client: GarminAccountClient, now: Date = .now) async -> Set<String> {
        let settled = now.addingTimeInterval(-GarminSendConstants.recentSendGrace)
        let upcoming = TrainerSendStore(defaults: defaults).ledger().entries.compactMap { key, entry -> (key: String, id: Int64, day: Day)? in
            guard let record = entry.record, entry.updatedAt <= settled, let day = Day(iso: record.day), day >= currentDay else { return nil }
            return (key, record.workoutId, day)
        }
        guard let first = upcoming.map(\.day).min(), let last = upcoming.map(\.day).max(),
              let scheduled = try? await PlannedWorkouts.scheduledWorkoutIds(client: client, from: first, through: last) else { return [] }
        return Set(upcoming.filter { !scheduled.contains($0.id) }.map(\.key))
    }

    private func forgetDeletedOnGarmin(client: GarminAccountClient, session: GarminSendSession) async {
        let missing = await missingOnGarmin(client: client)
        guard !missing.isEmpty, await session.canContinue() else { return }
        session.markChanged()
        let store = TrainerSendStore(defaults: defaults)
        missing.forEach { store.remove(key: $0) }
    }

    func reloadForPublish() async {
        reloadForSend()
        await settleAutoAdjust()
    }

    private func reloadForSend() {
        reloadFromStore()
        reloadStrengthPlan()
        reloadCourseLibrary()
        reloadMFITPauses()
        reloadPublishedWeek()
    }

    func deletePlanAndSentWorkouts(client: GarminAccountClient?, appleWatch: Bool) async {
        let store = TrainerSendStore(defaults: defaults)
        let sent = TrainerSendBuilder.planRecords(store.records(), from: currentDay)
        deletePlan()
        if appleWatch {
            guard !sent.isEmpty else { return }
            _ = await sendToAppleWatch([], stale: sent)
        } else if let client {
            _ = await garminSends.run(waitsForOtherDevice: true, removesOnly: true) { session in
                reloadForSend()
                let sent = plan == nil ? TrainerSendBuilder.planRecords(store.records(), from: currentDay) : []
                return sent.isEmpty ? nil : await deliver([], stale: sent, client: client, session: session)
            }
        }
    }

    func unscheduleReplacedMFIT(on days: [Day], client: GarminAccountClient) async {
        _ = await garminSends.run(waitsForOtherDevice: true, removesOnly: true) { session in
            let created = Set(TrainerSendStore(defaults: defaults).records().values.map(\.workoutId))
            for day in days {
                guard await session.canContinue() else { return }
                _ = try? await GarminPlannedUpload.unscheduleStrength(client: client, on: day, keeping: created)
            }
        }
    }

    var sendsToGarmin: Bool {
        WatchKind.stored(in: defaults) == .garmin && hasGarminAccount()
    }

    private var pendingFilter: (filter: TrainerSendFilter, settings: TrainerSendSettings) {
        let settings = TrainerSendStore(defaults: defaults).settings()
        return (settings.runFromTrainer ? .both : .strength, settings)
    }

    func pendingGarminSends() -> Int {
        let (filter, settings) = pendingFilter
        let records = TrainerSendStore(defaults: defaults).records()
        return pendingItems(sendItems(filter, settings: settings), records: records).count
    }

    @discardableResult
    func sendPendingToGarmin(client: GarminAccountClient) async -> GarminSendOutcome<TrainerSendResult?> {
        let (filter, settings) = pendingFilter
        return await sendSelection(filter, settings: settings, excluding: [], client: client)
    }

    func sendSelection(
        _ filter: TrainerSendFilter, settings: TrainerSendSettings, excluding: Set<String>, client: GarminAccountClient
    ) async -> GarminSendOutcome<TrainerSendResult?> {
        await garminSends.run(waitsForOtherDevice: true) { session in
            reloadForSend()
            await forgetDeletedOnGarmin(client: client, session: session)
            let items = sendItems(filter, settings: settings)
            let stale = staleSends(filter, items: items, store: TrainerSendStore(defaults: defaults))
            return await deliver(items.filter { !excluding.contains($0.key) }, stale: stale, client: client, session: session)
        }
    }

    func checkWatchPending() async {
        let tomorrow = currentDay.adding(days: 1)
        let store = TrainerSendStore(defaults: defaults)
        let enabled = sendsToGarmin && StrengthPlanEndNotifier.runsOnPhone
        let items = enabled ? sendItems(pendingFilter.filter, settings: store.settings()).filter { $0.day == tomorrow } : []
        await watchPendingNotifier.update(tomorrow: tomorrow, items: items, records: store.records(), enabled: enabled)
    }

    private func outsideSends(_ store: TrainerSendStore) -> [(key: String, record: TrainerSentRecord)] {
        let records = store.records()
        let outside = TrainerSendWindow.outside(
            records, before: TrainerSendWindow.keptFrom(today: currentDay, weekStart: sendWeekStart), last: sendLastDay,
            protectedAfter: protectedSendAfter
        )
        return TrainerSendWindow.union(outside, TrainerSendWindow.paused(records, pauses: mfitPauses, from: currentDay))
    }

    func autoSend(client: GarminAccountClient?, cleans: Bool = true) async {
        guard let client, garminSends.sendsFromThisDevice else { return }
        await loadSendHistory()
        guard canAutoSend else { return }
        let missing = TrainerSendStore(defaults: defaults).settings().auto == nil ? [] : await missingOnGarmin(client: client)
        guard hasAutoSendWork(ignoring: missing) else { return }
        _ = await garminSends.run { await autoSend(client: client, session: $0, cleans: cleans) }
    }

    func autoSend(client: GarminAccountClient, session: GarminSendSession, cleans: Bool = true) async {
        await loadSendHistory()
        guard canAutoSend else { return }
        reloadForSend()
        if TrainerSendStore(defaults: defaults).settings().auto != nil {
            await forgetDeletedOnGarmin(client: client, session: session)
        }
        let work = autoSendWork()
        guard hasAutoSendWork() else { return }
        _ = await deliver(work.items, stale: work.stale, client: client, session: session, cleans: cleans)
    }

    var canAutoSend: Bool {
        hasHistory && (garminSends.isPhone || historyReady())
    }

    func hasAutoSendWork(ignoring missing: Set<String> = []) -> Bool {
        hasWatchWork(ignoring: missing) || hasOrphansToRemove()
    }

    func hasWatchWork(ignoring missing: Set<String> = []) -> Bool {
        let work = autoSendWork()
        let records = TrainerSendStore(defaults: defaults).records().filter { !missing.contains($0.key) }
        return !work.stale.isEmpty || !pendingItems(work.items, records: records).isEmpty
    }

    func hasOrphansToRemove(now: Date = .now) -> Bool {
        TrainerSendStore(defaults: defaults).orphans().contains { id in
            orphanFailures[id].map { now.timeIntervalSince($0) >= TrainerSendConstants.orphanRetryDelay } ?? true
        }
    }

    private func autoSendWork() -> (items: [TrainerSendItem], stale: [(key: String, record: TrainerSentRecord)]) {
        let store = TrainerSendStore(defaults: defaults)
        let settings = store.settings()
        guard let filter = settings.auto else { return ([], outsideSends(store)) }
        let items = sendItems(filter, settings: settings)
        let entries = store.ledger().entries
        let lastSync = lastActivitySync()
        let isRecent = lastSync.map { Date.now.timeIntervalSince($0) <= TrainerSendConstants.recentActivitySync } ?? false
        return (
            items.filter { sendsAutomatically($0, entry: entries[$0.key], lastSync: lastSync, trusted: garminSends.isPhone || isRecent) },
            TrainerSendWindow.union(staleSends(filter, items: items, store: store), outsideSends(store))
        )
    }

    private func sendsAutomatically(_ item: TrainerSendItem, entry: TrainerSendLedgerEntry?, lastSync: Date?, trusted: Bool) -> Bool {
        guard let record = entry?.record else {
            guard item.kind == .run, plan?.replacedDays.contains(item.day) == true else { return true }
            guard let removedAt = entry?.updatedAt else { return trusted }
            return lastSync.map { $0 > removedAt } ?? false
        }
        guard !trusted else { return true }
        return switch TrainerSendBuilder.difference(item, record: record) {
        case .none, .content: true
        case .localData, .unknown: false
        }
    }
}
