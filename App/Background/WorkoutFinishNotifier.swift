import Foundation
import HealthKit
import LoopCore
import SwiftData
import UIKit

@MainActor final class WorkoutFinishNotifier {
    static let shared = WorkoutFinishNotifier()

    private typealias C = WorkoutNoticeConstants

    private let store = HKHealthStore()
    private let fixedDefaults: UserDefaults?
    private let scheduler = NoticeInboxScheduler.standard
    private var observing = false
    private var processing = false
    private var rerun = false
    private var rerunNewRun = false
    private var wokeAt = Date.now
    private var backgroundTask = UIBackgroundTaskIdentifier.invalid
    private weak var model: AppModel?

    init(defaults: UserDefaults? = nil) {
        self.fixedDefaults = defaults
    }

    private var defaults: UserDefaults { fixedDefaults ?? AccountScope.current.defaults }

    var enabled: Bool { defaults.object(forKey: C.enabledKey) as? Bool ?? C.defaultEnabled }

    private var enabledAt: Date? { defaults.object(forKey: C.enabledAtKey) as? Date }

    private var supported: Bool { UIDevice.current.userInterfaceIdiom == .phone }

    func requestAccess() async {
        guard supported, HKHealthStore.isHealthDataAvailable() else { return }
        try? await store.requestAuthorization(toShare: [], read: Set(observedTypes))
    }

    func start(model: AppModel) {
        guard enabled, supported, HKHealthStore.isHealthDataAvailable() else { return }
        self.model = model
        if enabledAt == nil {
            defaults.set(Date.now, forKey: C.enabledAtKey)
            C.logger.info("aviso ligado, enabledAt gravado")
        }
        if !observing {
            observing = true
            observedTypes.forEach(observe)
        }
        for type in observedTypes {
            store.enableBackgroundDelivery(for: type, frequency: .immediate) { _, error in
                if let error { C.logger.error("background delivery de \(type.identifier, privacy: .public) falhou: \(error.localizedDescription, privacy: .public)") }
            }
        }
    }

    private var observedTypes: [HKSampleType] {
        [HKObjectType.workoutType()] + C.wakeTypes.map { HKQuantityType($0) }
    }

    private func observe(_ type: HKSampleType) {
        let query = HKObserverQuery(sampleType: type, predicate: nil) { [weak self] _, completion, error in
            nonisolated(unsafe) let completion = completion
            if let error {
                C.logger.error("observer com erro: \(error.localizedDescription, privacy: .public)")
                completion()
                return
            }
            Task { @MainActor in
                C.logger.info("dado novo no Health: \(type.identifier, privacy: .public)")
                if let self, let model = self.model {
                    let woke = Date.now
                    let newRun = await self.noteHealthRun()
                    if let newRun { await self.sendFirstStage(newRun, container: model.container, wokeAt: woke) }
                    await self.refresh(model: model, newRun: newRun != nil, wokeAt: woke)
                }
                completion()
            }
        }
        store.execute(query)
    }

    private func noteHealthRun() async -> HealthRun? {
        guard enabled, supported, let enabledAt else { return nil }
        let matched = defaults.object(forKey: C.matchedStartKey) as? Date
        let run = await latestHealthRun()
        let interval = run.map { DateInterval(start: $0.start, end: $0.end) }
        guard let expected = WorkoutNoticeSelection.newExpectation(healthRun: interval, enabledAt: enabledAt, matchedStart: matched, current: expectedRun, now: .now, window: C.expectedRunWindow) else { return nil }
        saveExpectedRun(expected)
        C.logger.info("corrida nova no Health, esperando o Garmin")
        return run
    }

    private func sendFirstStage(_ run: HealthRun, container: ModelContainer, wokeAt: Date) async {
        let since = run.start.addingTimeInterval(-C.matchTolerance)
        let notified = Set(notifiedIds)
        let runs = await Task.detached(priority: .userInitiated) {
            WorkoutNoticeSelection.finishedRuns(since: since, in: ModelContext(container))
        }.value
        let sent = firstStageStarts
        guard WorkoutFirstNotice.shouldSend(start: run.start, end: run.end, sent: sent, runs: runs, notified: notified, tolerance: C.matchTolerance) else { return }
        await scheduler.schedule(id: WorkoutFirstNotice.id(start: run.start), title: C.firstStageTitle, text: WorkoutFirstNotice.body(distance: run.distance, duration: run.duration), link: DeepLinkConstants.workouts, at: nil)
        defaults.set(WorkoutFirstNotice.remember(run.start, in: sent, limit: C.notifiedLimit), forKey: C.firstStageKey)
        C.logger.info("1ª etapa agendada em \(Date.now.timeIntervalSince(wokeAt), format: .fixed(precision: 1), privacy: .public) s")
    }

    private var firstStageStarts: [Date] {
        defaults.array(forKey: C.firstStageKey) as? [Date] ?? []
    }

    private func latestHealthRun() async -> HealthRun? {
        let window = HKQuery.predicateForSamples(withStart: Date.now.addingTimeInterval(-C.recentWindow), end: nil)
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [window, HKQuery.predicateForWorkouts(with: .running)])
        let latest = [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: predicate, limit: 1, sortDescriptors: latest) { _, samples, _ in
                let workout = samples?.first as? HKWorkout
                continuation.resume(returning: workout.map(Self.healthRun))
            }
            store.execute(query)
        }
    }

    nonisolated private static func healthRun(_ workout: HKWorkout) -> HealthRun {
        let distance = workout.statistics(for: HKQuantityType(.distanceWalkingRunning))?.sumQuantity()?.doubleValue(for: .meter())
        return HealthRun(start: workout.startDate, end: workout.endDate, distance: distance, duration: workout.duration)
    }

    private func disableDelivery() {
        observedTypes.forEach { store.disableBackgroundDelivery(for: $0) { _, _ in } }
    }

    func detach() {
        model = nil
        disableDelivery()
    }

    func stop() {
        defaults.removeObject(forKey: C.enabledAtKey)
        disableDelivery()
    }

    func refresh(model: AppModel, newRun: Bool = false, wokeAt woke: Date = .now) async {
        guard enabled, supported, let enabledAt else { return }
        guard UIApplication.shared.applicationState != .active else {
            await deliverReady(model: model)
            return
        }
        guard !processing else {
            rerun = true
            rerunNewRun = rerunNewRun || newRun
            return
        }
        processing = true
        defer { processing = false }
        var forced = newRun
        wokeAt = woke
        repeat {
            rerun = false
            await process(model: model, enabledAt: enabledAt, forced: forced)
            wokeAt = .now
            forced = rerunNewRun
            rerunNewRun = false
        } while rerun
    }

    func deliverReady(model: AppModel) async {
        guard enabled, supported, let enabledAt, !processing else { return }
        wokeAt = .now
        var queue = PendingWorkoutQueue.load(defaults: defaults)
        queue.prune(now: .now, lifetime: C.recentWindow)
        await deliverFromStore(model: model, enabledAt: enabledAt, queue: &queue)
    }

    private func process(model: AppModel, enabledAt: Date, forced: Bool) async {
        let now = Date.now
        var queue = PendingWorkoutQueue.load(defaults: defaults)
        queue.prune(now: now, lifetime: C.recentWindow)
        queue.save(defaults: defaults)
        let lastCheck = defaults.object(forKey: C.lastCheckKey) as? Date
        let pending = hasWork(queue, now: now)
        let check = WorkoutNoticeSelection.nextCheck(forced: forced, pending: pending, lastCheck: lastCheck, now: now, interval: C.garminCheckInterval)
        C.logger.info("checagem decidida em \(self.elapsed, format: .fixed(precision: 1), privacy: .public) s, corrida nova: \(forced), pendente: \(pending)")
        if case .after(let next) = check {
            C.logger.info("checagem no Garmin feita há pouco, próxima agendada")
            BackgroundSync.scheduleWorkoutRetry(at: next)
            return
        }

        beginBackgroundTask(model: model)
        defer { endBackgroundTask() }
        await syncAndDeliver(model: model, enabledAt: enabledAt, queue: &queue)
        var attempt = 0
        while hasWork(queue, now: .now), WorkoutQuickRetry.shouldRetry(attempt: attempt, remaining: UIApplication.shared.backgroundTimeRemaining) {
            attempt += 1
            try? await Task.sleep(for: C.quickRetryDelay)
            guard !Task.isCancelled else { break }
            C.logger.info("nota ainda não saiu, tentativa rápida \(attempt)")
            await syncAndDeliver(model: model, enabledAt: enabledAt, queue: &queue)
        }
        await model.finishWorkoutSync()
        C.logger.info("pós-sync terminou em \(self.elapsed, format: .fixed(precision: 1), privacy: .public) s")
        await model.strava.sendPending()
        await model.strava.notifyNewRuns()
        guard hasWork(queue, now: .now) else { return }
        BackgroundSync.scheduleWorkoutRetry()
        let pendingCount = queue.items.count
        C.logger.info("aviso adiado, pendentes: \(pendingCount)")
    }

    private func hasWork(_ queue: PendingWorkoutQueue, now: Date) -> Bool {
        WorkoutNoticeSelection.awaitsNotice(queue: queue, expected: expectedRun, now: now)
    }

    private var elapsed: TimeInterval { Date.now.timeIntervalSince(wokeAt) }

    private func syncAndDeliver(model: AppModel, enabledAt: Date, queue: inout PendingWorkoutQueue) async {
        C.logger.info("sync leve começou em \(self.elapsed, format: .fixed(precision: 1), privacy: .public) s")
        let synced = await model.syncWorkoutFinished()
        C.logger.info("sync leve terminou em \(self.elapsed, format: .fixed(precision: 1), privacy: .public) s, ok: \(synced)")
        if synced { defaults.set(Date.now, forKey: C.lastCheckKey) }
        await ActivityWeatherStore.refresh(container: model.container)
        C.logger.info("clima pronto em \(self.elapsed, format: .fixed(precision: 1), privacy: .public) s")
        await deliverFromStore(model: model, enabledAt: enabledAt, queue: &queue)
        CrossingMapStore.refreshInBackground(container: model.container)
    }

    private func deliverFromStore(model: AppModel, enabledAt: Date, queue: inout PendingWorkoutQueue) async {
        let now = Date.now
        let container = model.container
        let runs = await Task.detached(priority: .utility) {
            WorkoutNoticeSelection.finishedRuns(since: now.addingTimeInterval(-C.fetchWindow), in: ModelContext(container))
        }.value
        if let expected = expectedRun, WorkoutNoticeSelection.matches(expected, runs: runs, tolerance: C.matchTolerance) {
            defaults.set(expected.start, forKey: C.matchedStartKey)
            saveExpectedRun(nil)
        }
        let due = WorkoutNoticeSelection.due(records: runs, enabledAt: enabledAt, now: now, notified: Set(notifiedIds), window: C.recentWindow)
        due.forEach { queue.add(PendingWorkout(activityId: $0.activityId, end: $0.end, start: $0.start)) }
        let pending = queue.items.count
        C.logger.info("corridas novas: \(due.count), pendentes: \(pending)")
        let runStarts = runs.filter { ActivityTypeKey.isRun($0.typeKey) }.map(\.start)
        for item in queue.items {
            await deliver(item, runStarts: runStarts, container: container, queue: &queue)
        }
        queue.save(defaults: defaults)
    }

    private func deliver(_ item: PendingWorkout, runStarts: [Date], container: ModelContainer, queue: inout PendingWorkoutQueue) async {
        let status = await Task.detached(priority: .utility) {
            WorkoutNotice.status(activityId: item.activityId, in: ModelContext(container))
        }.value
        switch status {
        case .ready(let content):
            if !notifiedIds.contains(content.activityId) {
                let firstStart = WorkoutFirstNotice.firstStageStart(runStart: item.start, firstStageStarts: firstStageStarts, runStarts: runStarts, tolerance: C.matchTolerance)
                let id = WorkoutFirstNotice.finalId(activityId: content.activityId, firstStageStart: firstStart)
                scheduler.inbox.remove(id: id)
                await scheduler.schedule(id: id, title: content.title, text: content.body, link: DeepLink.workoutURL(content.activityId), at: nil)
                if let firstStart { defaults.set(WorkoutFirstNotice.consume(firstStart, in: firstStageStarts), forKey: C.firstStageKey) }
                rememberActivity(content.activityId)
                C.logger.info("aviso agendado em \(self.elapsed, format: .fixed(precision: 1), privacy: .public) s, atividade \(content.activityId)")
            }
            queue.remove(activityId: item.activityId)
        case .unavailable:
            C.logger.info("atividade \(item.activityId) não vai ter nota, saiu da fila")
            rememberActivity(item.activityId)
            queue.remove(activityId: item.activityId)
        case .waiting:
            C.logger.info("atividade \(item.activityId) ainda sem nota em \(self.elapsed, format: .fixed(precision: 1), privacy: .public) s")
        }
    }

    private func beginBackgroundTask(model: AppModel) {
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: C.backgroundTaskName) { [weak self] in
            MainActor.assumeIsolated {
                C.logger.info("tempo em segundo plano acabou")
                model.cancelSync()
                BackgroundSync.scheduleWorkoutRetry()
                self?.endBackgroundTask()
            }
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private var expectedRun: ExpectedRun? {
        WorkoutNoticeSelection.storedExpectation(defaults: defaults)
    }

    private func saveExpectedRun(_ run: ExpectedRun?) {
        defaults.set(run.flatMap { try? JSONEncoder().encode($0) }, forKey: C.expectedKey)
    }

    private var notifiedIds: [Int64] {
        (defaults.array(forKey: C.notifiedKey) as? [NSNumber])?.map(\.int64Value) ?? []
    }

    private func rememberActivity(_ id: Int64) {
        let ids = (notifiedIds + [id]).suffix(C.notifiedLimit)
        defaults.set(ids.map { NSNumber(value: $0) }, forKey: C.notifiedKey)
    }
}
