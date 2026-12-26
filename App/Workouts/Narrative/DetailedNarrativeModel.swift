import Foundation
import LoopCore
import Observation
import Storage
import SwiftData
import UIKit

@MainActor @Observable final class DetailedNarrativeModel {
    @ObservationIgnored var client: () -> DetailedNarrativeClient? = { nil }
    @ObservationIgnored var watch: () -> WatchKind? = { nil }
    @ObservationIgnored var isActive: () -> Bool = { UIApplication.shared.applicationState != .background }
    @ObservationIgnored var pull: () async -> Void = {}
    @ObservationIgnored var push: () -> Void = {}
    @ObservationIgnored var settleScores: () async -> Void = {}
    @ObservationIgnored var plannedMeters: (_ activityId: Int64, _ day: String) -> Double? = { _, _ in nil }

    private(set) var queue: [DetailedNarrativeJob] = []
    private(set) var writing: Int64?
    private var revision = 0
    @ObservationIgnored private var runner: Task<Void, Never>?
    @ObservationIgnored private var background = UIBackgroundTaskIdentifier.invalid
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let store: DetailedNarrativeStore
    @ObservationIgnored private let preference: DetailedNarrativePreference
    @ObservationIgnored private let now: () -> Date

    private typealias C = DetailedNarrativeConstants

    init(container: ModelContainer, defaults: UserDefaults, now: @escaping () -> Date = { .now }) {
        self.container = container
        self.store = DetailedNarrativeStore(defaults: defaults)
        self.preference = DetailedNarrativePreference(defaults: defaults)
        self.now = now
    }

    func narrative(_ activityId: Int64) -> DetailedNarrative? {
        _ = revision
        return store.narrative(activityId)
    }

    func status(_ activityId: Int64) -> DetailedNarrativeStatus {
        _ = revision
        if isQueued(activityId) { return .writing }
        guard let record = pending(activityId), store.wait(backfill: !isRecent(record), now: now())?.isLimit == true else { return .app }
        return .limit
    }

    func requestAutomatic() {
        guard preference.isEnabled else { return }
        preference.startWeek(today: Day.today(now: now()))
        let start = earliestStart
        let runs = FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.start >= start }, sortBy: [SortDescriptor(\.start, order: .reverse)])
        request(((try? container.mainContext.fetch(runs)) ?? []).map(\.activityId))
    }

    func request(_ activityIds: [Int64]) {
        enqueue(activityIds.compactMap { id in
            pending(id).flatMap { record in
                isRecent(record) ? job(record, .recent) : isInWeek(record) ? job(record, .week) : nil
            }
        })
    }

    func open(_ activityId: Int64) {
        guard let record = pending(activityId) else { return }
        enqueue([job(record, isRecent(record) ? .recent : .opened)])
    }

    private func job(_ record: ActivityRecord, _ priority: DetailedNarrativePriority) -> DetailedNarrativeJob {
        DetailedNarrativeJob(activityId: record.activityId, start: record.start, priority: priority)
    }

    private func isQueued(_ activityId: Int64) -> Bool {
        writing == activityId || queue.contains { $0.activityId == activityId }
    }

    private func enqueue(_ jobs: [DetailedNarrativeJob]) {
        for job in jobs where writing != job.activityId && canRequest(job.activityId) {
            if let index = queue.firstIndex(where: { $0.activityId == job.activityId }) {
                guard job.priority < queue[index].priority else { continue }
                queue.remove(at: index)
            }
            queue.insert(job, at: queue.firstIndex { job.goesBefore($0) } ?? queue.count)
        }
        guard runner == nil, !queue.isEmpty else { return }
        runner = Task { [weak self] in await self?.run() }
    }

    func finish() async {
        await runner?.value
    }

    func stop() async {
        runner?.cancel()
        await runner?.value
    }

    private func run() async {
        beginBackgroundTask()
        await pull()
        await settleScores()
        var isPulled = true
        while !queue.isEmpty {
            if !isPulled { await pull() }
            isPulled = false
            guard !queue.isEmpty else { break }
            let job = queue.removeFirst()
            guard !Task.isCancelled, canRequest(job.activityId) else { continue }
            writing = job.activityId
            await write(job.activityId)
            writing = nil
        }
        revision += 1
        runner = nil
        endBackgroundTask()
    }

    private func beginBackgroundTask() {
        background = UIApplication.shared.beginBackgroundTask { [weak self] in
            MainActor.assumeIsolated { self?.endBackgroundTask() }
        }
    }

    private func endBackgroundTask() {
        guard background != .invalid else { return }
        UIApplication.shared.endBackgroundTask(background)
        background = .invalid
    }

    private func write(_ activityId: Int64) async {
        guard let record = pending(activityId) else { return }
        let backfill = !isRecent(record)
        let planned = record.localDay.flatMap { plannedMeters(activityId, $0) }
        let container = container
        let watch = watch()
        let request = await Task.detached(priority: .userInitiated) { () -> DetailedNarrativeRequest? in
            DetailedNarrativeSource.load(activityId: activityId, container: container, watch: watch, plannedMeters: planned)
                .map { DetailedNarrativeFacts.request($0, key: DetailedNarrativeKey.make(activityId), backfill: backfill) }
        }.value
        guard let request, let client = client(), canRequest(activityId), !Task.isCancelled else { return }
        let attempts = store.attempts(activityId)
        store.setAttempts(attempts + 1, for: activityId)
        switch await client.generate(request) {
        case .written(let reply):
            await finish(DetailedNarrativeCheck.accepted(reply, request: request), for: activityId)
        case .failed:
            giveUp(activityId)
        case .lost:
            break
        case .inProgress:
            store.setAttempts(attempts, for: activityId)
            await pull()
        case .alreadyGenerated:
            await pull()
            giveUp(activityId)
        case .dailyLimit, .backfillLimit:
            hold(backfill ? .backfill : .recent, until: DetailedNarrativeQuota.nextDay(after: now()), activityId: activityId, attempts: attempts)
        case .monthlyLimit:
            hold(.all, until: DetailedNarrativeQuota.nextMonth(after: now()), activityId: activityId, attempts: attempts)
        case .unavailable:
            hold(.all, until: DetailedNarrativeQuota.nextDay(after: now()), isLimit: false, activityId: activityId, attempts: attempts)
        case .offline:
            store.setAttempts(attempts, for: activityId)
            queue.removeAll()
        }
    }

    private func finish(_ narrative: DetailedNarrative, for activityId: Int64) async {
        guard narrative != .empty else { return giveUp(activityId) }
        await pull()
        if store.narrative(activityId) == nil {
            store.save(narrative, for: activityId)
            push()
        }
        revision += 1
    }

    private func giveUp(_ activityId: Int64) {
        store.setAttempts(C.maxAttempts, for: activityId)
        revision += 1
    }

    private func hold(_ scope: DetailedNarrativeScope, until: Date, isLimit: Bool = true, activityId: Int64, attempts: Int) {
        store.setAttempts(attempts, for: activityId)
        store.setWait(DetailedNarrativeWait(until: until, isLimit: isLimit), scope: scope)
        revision += 1
    }

    private func canRequest(_ activityId: Int64) -> Bool {
        guard client() != nil, isActive(), let record = pending(activityId) else { return false }
        return store.wait(backfill: !isRecent(record), now: now()) == nil
    }

    private func pending(_ activityId: Int64) -> ActivityRecord? {
        guard preference.isEnabled, DetailedNarrativePrivacy.canSend(activityId), store.narrative(activityId) == nil,
              store.attempts(activityId) < C.maxAttempts else { return nil }
        var descriptor = FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.activityId == activityId })
        descriptor.fetchLimit = 1
        guard let record = try? container.mainContext.fetch(descriptor).first, ActivityTypeKey.isRun(record.typeKey),
              record.fitProcessed, ScoreReadiness.pending(record, now: now()) == nil else { return nil }
        return record
    }

    private func isRecent(_ record: ActivityRecord) -> Bool {
        record.start >= recentStart
    }

    private func isInWeek(_ record: ActivityRecord) -> Bool {
        guard let first = preference.firstDay, let day = record.localDay.flatMap(Day.init(iso:)) else { return false }
        return day >= first
    }

    private var recentStart: Date {
        now().addingTimeInterval(-Double(C.recentDays) * WorkoutDetailConstants.secondsPerDay)
    }

    private var earliestStart: Date {
        guard let first = preference.firstDay else { return recentStart }
        let days = Double(first.days(until: Day.today(now: now())) + 1)
        return min(recentStart, now().addingTimeInterval(-days * WorkoutDetailConstants.secondsPerDay))
    }
}
