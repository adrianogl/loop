import Foundation
import Insights
import LoopCore

struct TrainerSendStore {
    var defaults: UserDefaults = AccountScope.current.defaults
    var now: () -> Date = { .now }

    private typealias C = TrainerSendConstants

    func records() -> [String: TrainerSentRecord] {
        ledger().entries.compactMapValues(\.record)
    }

    func record(_ record: TrainerSentRecord, key: String) {
        update { ledger in
            ledger.entries[key] = TrainerSendLedgerEntry(record: record, updatedAt: stamp(after: ledger, key: key))
            Self.closeAttempt(key, keeping: record.workoutId, in: &ledger)
        }
    }

    func remove(key: String) {
        update { $0.entries[key] = TrainerSendLedgerEntry(record: nil, updatedAt: stamp(after: $0, key: key)) }
    }

    func openAttempt(_ key: String) -> TrainerSendAttempt? {
        ledger().attempts?[key]
    }

    func begin(_ attempts: [String: TrainerSendAttempt]) {
        guard !attempts.isEmpty else { return }
        update { ledger in
            attempts.keys.forEach { Self.closeAttempt($0, keeping: nil, in: &ledger) }
            ledger.attempts = (ledger.attempts ?? [:]).merging(attempts) { _, new in new }
        }
    }

    func cancelAttempts(_ keys: [String]) {
        guard !keys.isEmpty else { return }
        update { ledger in keys.forEach { Self.closeAttempt($0, keeping: nil, in: &ledger) } }
    }

    func noteCreated(_ workoutId: Int64, key: String) {
        guard openAttempt(key) != nil else { return }
        update { $0.attempts?[key]?.created = workoutId }
    }

    func clearCreated(_ workoutId: Int64, key: String) {
        guard openAttempt(key)?.created == workoutId else { return }
        update { $0.attempts?[key]?.created = nil }
    }

    func leaveCreated(_ workoutId: Int64, key: String) {
        guard openAttempt(key)?.created != workoutId, !records().values.contains(where: { $0.workoutId == workoutId }) else { return }
        addOrphan(workoutId)
    }

    func fillSource(_ source: TrainerSendSource, key: String) {
        guard var record = records()[key], record.source == nil else { return }
        record.source = source
        self.record(record, key: key)
    }

    private static func closeAttempt(_ key: String, keeping workoutId: Int64?, in ledger: inout TrainerSendLedger) {
        if let created = ledger.attempts?[key]?.created, created != workoutId {
            ledger.orphans = Array(Set(ledger.orphans + [created])).sorted()
        }
        ledger.attempts?[key] = nil
    }

    private func stamp(after ledger: TrainerSendLedger, key: String) -> Date {
        let previous = [ledger.entries[key]?.updatedAt, ledger.attempts?[key]?.startedAt].compactMap { $0 }.max()
        return max(now(), previous?.addingTimeInterval(C.stampStep) ?? .distantPast)
    }

    func orphans() -> [Int64] {
        ledger().orphans
    }

    func addOrphan(_ workoutId: Int64) {
        update { $0.orphans = Array(Set($0.orphans + [workoutId])).sorted() }
    }

    func clearOrphan(_ workoutId: Int64) {
        update { $0.orphans.removeAll { $0 == workoutId } }
    }

    func ledger() -> TrainerSendLedger {
        if let data = defaults.data(forKey: C.ledgerKey), let ledger = try? JSONDecoder().decode(TrainerSendLedger.self, from: data) {
            return ledger
        }
        guard let data = defaults.data(forKey: C.recordsKey),
              let legacy = try? JSONDecoder().decode([String: TrainerSentRecord].self, from: data) else { return TrainerSendLedger() }
        return TrainerSendLedger(entries: legacy.mapValues { TrainerSendLedgerEntry(record: $0, updatedAt: now()) })
    }

    @discardableResult
    func merge(remote: TrainerSendLedger) -> TrainerSendLedger {
        var merged = Self.merged(local: ledger(), remote: remote)
        merged = pruned(merged)
        write(merged)
        CoursedRunStore(defaults: defaults).absorb(merged.entries.compactMapValues(\.record))
        return merged
    }

    static func merged(local: TrainerSendLedger, remote: TrainerSendLedger) -> TrainerSendLedger {
        var result = TrainerSendLedger(orphans: Array(Set(local.orphans + remote.orphans)).sorted())
        var lost: [Int64] = []
        for key in Set(local.entries.keys).union(remote.entries.keys) {
            let mine = local.entries[key]
            let theirs = remote.entries[key]
            let winner: TrainerSendLedgerEntry? = switch (mine, theirs) {
            case let (mine?, theirs?): theirs.updatedAt > mine.updatedAt ? theirs : mine
            case let (mine?, nil): mine
            case let (nil, theirs?): theirs
            case (nil, nil): nil
            }
            result.entries[key] = winner.map { owned($0, among: [mine, theirs]) }
            for record in [mine, theirs].compactMap({ $0?.record }) where !record.isOutsideApp && record.workoutId != winner?.record?.workoutId {
                lost.append(record.workoutId)
            }
        }
        result.attempts = mergedAttempts(local.attempts, remote.attempts, entries: result.entries)
        for (key, attempt) in Array(local.attempts ?? [:]) + Array(remote.attempts ?? [:]) {
            guard let created = attempt.created, result.attempts?[key]?.created != created else { continue }
            if result.attempts?[key]?.startedAt == attempt.startedAt {
                result.attempts?[key]?.created = created
            } else {
                lost.append(created)
            }
        }
        let active = Set(result.entries.values.compactMap { $0.record?.workoutId })
        result.orphans = Array(Set(result.orphans + lost).subtracting(active)).sorted()
        return result
    }

    private static func owned(_ winner: TrainerSendLedgerEntry, among entries: [TrainerSendLedgerEntry?]) -> TrainerSendLedgerEntry {
        guard var record = winner.record, record.isOutsideApp,
              entries.contains(where: { $0?.record.map { $0.workoutId == record.workoutId && !$0.isOutsideApp } == true }) else { return winner }
        record.outsideApp = nil
        return TrainerSendLedgerEntry(record: record, updatedAt: winner.updatedAt)
    }

    private static func mergedAttempts(
        _ local: [String: TrainerSendAttempt]?, _ remote: [String: TrainerSendAttempt]?, entries: [String: TrainerSendLedgerEntry]
    ) -> [String: TrainerSendAttempt]? {
        let open = (local ?? [:]).merging(remote ?? [:]) { $0.startedAt >= $1.startedAt ? $0 : $1 }.filter { key, attempt in
            entries[key].map { $0.updatedAt <= attempt.startedAt } ?? true
        }
        return open.isEmpty ? nil : open
    }

    func settings() -> TrainerSendSettings {
        guard let data = defaults.data(forKey: C.settingsKey),
              let settings = try? JSONDecoder().decode(TrainerSendSettings.self, from: data) else { return TrainerSendSettings() }
        return settings
    }

    func save(_ settings: TrainerSendSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: C.settingsKey)
    }

    func lastFailure() -> TrainerSendFailure? {
        defaults.data(forKey: C.lastFailureKey).flatMap { try? JSONDecoder().decode(TrainerSendFailure.self, from: $0) }
    }

    func saveLastResult(_ result: TrainerSendResult) {
        guard result.failed > 0 else {
            defaults.removeObject(forKey: C.lastFailureKey)
            return
        }
        let failure = TrainerSendFailure(at: now(), failed: result.failed, reason: result.firstError)
        defaults.set(try? JSONEncoder().encode(failure), forKey: C.lastFailureKey)
    }

    private func update(_ change: (inout TrainerSendLedger) -> Void) {
        var current = ledger()
        change(&current)
        write(pruned(current))
        SyncDocumentStamp(defaults: defaults, syncedKey: C.ledgerSyncedStampKey, documentKey: C.ledgerDocumentStampKey)
            .bumpForLocalChange(newestEntry: current.updatedAt, now: now())
    }

    private func pruned(_ ledger: TrainerSendLedger) -> TrainerSendLedger {
        let oldest = Day.today(now: now()).adding(days: -C.ledgerKeepDays)
        var result = ledger
        result.entries = ledger.entries.filter { _, entry in
            guard let day = entry.record.flatMap({ Day(iso: $0.day) }) else { return entry.updatedAt > now().addingTimeInterval(-Double(C.ledgerKeepDays) * 86_400) }
            return day >= oldest
        }
        let attempts = (ledger.attempts ?? [:]).filter { _, attempt in Day(iso: attempt.day).map { $0 >= oldest } ?? false }
        result.attempts = attempts.isEmpty ? nil : attempts
        return result
    }

    private func write(_ ledger: TrainerSendLedger) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(ledger) else { return }
        defaults.set(data, forKey: C.ledgerKey)
        defaults.removeObject(forKey: C.recordsKey)
    }
}
