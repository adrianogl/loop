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
        StrengthPlanEndNotifier.runsOnPhone ? nil : currentDay.weekStart.adding(days: TrainerSendConstants.weekLastOffset)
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
        let cache = StrengthProgramStore().load()
        for day in days {
            if filter.kinds.contains(.run), settings.runFromTrainer, !isReplacedDone(day), let workout = plan?.workouts.first(where: { $0.day == day }),
               let item = TrainerSendBuilder.runItem(
                   workout, thresholdHeartRate: threshold, maxHeartRate: maxHeartRate, course: resolvedCourse(for: workout)
               ) {
                items.append(item)
            }
            if filter.kinds.contains(.strength), plan != nil {
                for session in trainerSessions(on: day) {
                    if let workout = strengthWorkout(sessionId: session.id, day: day, prefs: prefs, cache: cache),
                       let item = TrainerSendBuilder.strengthItem(workout, sessionId: session.id, day: day) {
                        items.append(item)
                    }
                }
            }
        }
        if filter.kinds.contains(.strength), settings.sendsMFIT, let program = cache.program {
            let last = TrainerSendWindow.mfitLast(programEnd: MFITSendBuilder.end(program, today: currentDay), windowLast: sendLastDay)
            if last >= currentDay {
                let workouts = StrengthSchedule().workouts(program, from: currentDay, through: last)
                items += MFITSendBuilder.items(workouts: workouts, replaced: replacesMFIT, catalogId: MFITSendBuilder.catalogId)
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
        TrainerSendBuilder.runItem(workout, thresholdHeartRate: thresholdHeartRate, maxHeartRate: maxHeartRate, course: resolvedCourse(for: workout))
    }

    func sendToGarmin(_ items: [TrainerSendItem], stale: [(key: String, record: TrainerSentRecord)], client: GarminAccountClient) async -> TrainerSendResult? {
        guard !isSendingToGarmin, StrengthPlanEndNotifier.runsOnPhone || items.isEmpty else { return nil }
        isSendingToGarmin = true
        defer { isSendingToGarmin = false }
        let store = TrainerSendStore()
        await cleanGarmin(client: client, store: store)
        let result = await TrainerSender.send(items, stale: stale, client: client, store: store)
        store.saveLastResult(result)
        await refreshChangeWatch()
        await checkWatchPending()
        return result
    }

    func sendToAppleWatch(_ items: [TrainerSendItem], stale: [(key: String, record: TrainerSentRecord)]) async -> TrainerSendResult? {
        guard !isSendingToGarmin else { return nil }
        isSendingToGarmin = true
        defer { isSendingToGarmin = false }
        return await AppleWorkoutSender.send(items, stale: stale, store: TrainerSendStore())
    }

    func cleanGarmin(client: GarminAccountClient, store: TrainerSendStore) async {
        for id in store.orphans() {
            do {
                try await GarminPlannedUpload.delete(client: client, workoutId: id)
                store.clearOrphan(id)
            } catch {}
        }
        let last = currentDay.adding(days: TrainerSendConstants.legacyCleanupDays)
        guard let scheduled = try? await PlannedWorkouts.scheduledWorkouts(client: client, from: currentDay, through: last) else { return }
        let keys = Dictionary(store.records().map { ($0.value.workoutId, $0.key) }, uniquingKeysWith: { first, _ in first })
        for item in scheduled where item.title.hasPrefix(TrainerSendConstants.legacyNamePrefix) {
            guard (try? await GarminPlannedUpload.delete(client: client, workoutId: item.workoutId)) != nil else { continue }
            if let key = keys[item.workoutId] { store.remove(key: key) }
        }
    }

    func forgetDeletedOnGarmin(client: GarminAccountClient, store: TrainerSendStore = TrainerSendStore()) async {
        let upcoming = store.records().filter { Day(iso: $0.value.day).map { $0 >= currentDay } ?? false }
        let days = upcoming.values.compactMap { Day(iso: $0.day) }
        guard let first = days.min(), let last = days.max(),
              let scheduled = try? await PlannedWorkouts.scheduledWorkoutIds(client: client, from: first, through: last) else { return }
        for (key, record) in upcoming where !scheduled.contains(record.workoutId) {
            store.remove(key: key)
        }
    }

    func deletePlanAndSentWorkouts(client: GarminAccountClient?, appleWatch: Bool) async {
        let store = TrainerSendStore()
        let sent = TrainerSendBuilder.planRecords(store.records(), from: currentDay)
        deletePlan()
        guard !sent.isEmpty else { return }
        if appleWatch {
            _ = await sendToAppleWatch([], stale: sent)
        } else if let client {
            _ = await sendToGarmin([], stale: sent, client: client)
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
        return sendItems(filter, settings: settings).filter { TrainerSendBuilder.status($0, records: records) != .current }.count
    }

    @discardableResult
    func sendPendingToGarmin(client: GarminAccountClient) async -> TrainerSendResult? {
        guard StrengthPlanEndNotifier.runsOnPhone else { return nil }
        let (filter, settings) = pendingFilter
        let store = TrainerSendStore(defaults: defaults)
        await forgetDeletedOnGarmin(client: client, store: store)
        let items = sendItems(filter, settings: settings)
        return await sendToGarmin(items, stale: staleSends(filter, items: items, store: store), client: client)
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

    func autoSend(client: GarminAccountClient?) async {
        let store = TrainerSendStore()
        let settings = store.settings()
        guard let client, !isSendingToGarmin, StrengthPlanEndNotifier.runsOnPhone else { return }
        guard let filter = settings.auto else {
            let outside = outsideSends(store)
            if !outside.isEmpty { _ = await sendToGarmin([], stale: outside, client: client) }
            return
        }
        await forgetDeletedOnGarmin(client: client, store: store)
        let items = sendItems(filter, settings: settings)
        let stale = TrainerSendWindow.union(staleSends(filter, items: items, store: store), outsideSends(store))
        let records = store.records()
        guard !stale.isEmpty || items.contains(where: { TrainerSendBuilder.status($0, records: records) != .current }) else { return }
        _ = await sendToGarmin(items, stale: stale, client: client)
    }
}
