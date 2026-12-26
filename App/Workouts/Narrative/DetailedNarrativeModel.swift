import Foundation
import LoopCore
import Observation
import Storage
import SwiftData
import UIKit

@MainActor @Observable final class DetailedNarrativeModel {
    @ObservationIgnored var watch: () -> WatchKind? = { nil }
    @ObservationIgnored var isActive: () -> Bool = { UIApplication.shared.applicationState != .background }
    @ObservationIgnored var pull: () async -> Void = {}
    @ObservationIgnored var push: () -> Void = {}
    @ObservationIgnored var settleScores: () async -> Void = {}
    @ObservationIgnored var plannedMeters: (_ activityId: Int64, _ day: String) -> Double? = { _, _ in nil }
    @ObservationIgnored var nextWorkout: (_ day: String) -> String? = { _ in nil }

    private(set) var queue: [DetailedNarrativeJob] = []
    private(set) var writing: Int64?
    private var revision = 0
    @ObservationIgnored private var runner: Task<Void, Never>?
    @ObservationIgnored private var background = UIBackgroundTaskIdentifier.invalid
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let gemini: GeminiModel
    @ObservationIgnored private let apple: AppleTextModel
    @ObservationIgnored private let store: DetailedNarrativeStore
    @ObservationIgnored private let preference: DetailedNarrativePreference
    @ObservationIgnored private let now: () -> Date

    private typealias C = DetailedNarrativeConstants

    init(container: ModelContainer, defaults: UserDefaults, gemini: GeminiModel, apple: AppleTextModel, now: @escaping () -> Date = { .now }) {
        self.container = container
        self.gemini = gemini
        self.apple = apple
        self.store = DetailedNarrativeStore(defaults: defaults)
        self.preference = DetailedNarrativePreference(defaults: defaults)
        self.now = now
    }

    func narrative(_ activityId: Int64) -> DetailedNarrative? {
        _ = revision
        return store.narrative(activityId)
    }

    func written(_ activityId: Int64, drafts: NarrativeDrafts) -> WrittenAnalysis {
        WrittenAnalysis.resolve(gemini: narrative(activityId), apple: apple.texts(DetailedNarrativeKey.make(activityId)), drafts: drafts)
    }

    func summary(_ activityId: Int64) -> WrittenSummary {
        WrittenSummary(activityId: activityId, gemini: narrative(activityId)?.topics)
    }

    func status(_ activityId: Int64) -> DetailedNarrativeStatus {
        _ = revision
        if isQueued(activityId) || apple.writing.contains(DetailedNarrativeKey.make(activityId)) { return .writing }
        guard let record = pending(activityId), gemini.block(.workout, isBackfill: !isRecent(record))?.isLimit == true else { return .app }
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

    func open(_ activityId: Int64, drafts: NarrativeDrafts) {
        if let record = pending(activityId) { enqueue([job(record, isRecent(record) ? .recent : .opened)]) }
        Task { [weak self] in
            await self?.finish()
            await self?.writeOnDevice(activityId, drafts: drafts)
        }
    }

    func writeOnDevice(_ activityId: Int64, drafts: NarrativeDrafts) async {
        guard store.narrative(activityId) == nil, isActive() else { return }
        await apple.write(drafts.sections.flatMap(\.paragraphs), for: DetailedNarrativeKey.make(activityId))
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
        let next = record.localDay.flatMap(nextWorkout)
        let container = container
        let watch = watch()
        let request = await Task.detached(priority: .userInitiated) { () -> DetailedNarrativeRequest? in
            DetailedNarrativeSource.load(activityId: activityId, container: container, watch: watch, plannedMeters: planned, nextWorkout: next)
                .map { DetailedNarrativeFacts.request($0) }
        }.value
        guard let request, canRequest(activityId), !Task.isCancelled else { return }
        let attempts = store.attempts(activityId)
        store.setAttempts(attempts + 1, for: activityId)
        switch await gemini.write(DetailedNarrativePrompt.make(request), use: .workout, text: DetailedNarrativeKey.make(activityId), isBackfill: backfill) {
        case .text(let text):
            let reply = try? JSONDecoder().decode(DetailedNarrativeReply.self, from: Data(text.utf8))
            await finish(reply.map { DetailedNarrativeCheck.accepted($0, request: request) } ?? .empty, for: activityId)
        case .failed:
            giveUp(activityId)
        case .lost:
            break
        case .blocked(.alreadyWritten):
            await pull()
            giveUp(activityId)
        case .blocked(let block):
            store.setAttempts(attempts, for: activityId)
            if case .paused = block { queue.removeAll() }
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

    private func canRequest(_ activityId: Int64) -> Bool {
        guard isActive(), let record = pending(activityId) else { return false }
        return gemini.block(.workout, isBackfill: !isRecent(record)) == nil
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
