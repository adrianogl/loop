import Foundation
import GarminAPI
import LoopCore

struct TrainerSendResult: Equatable {
    var sent = 0
    var removed = 0
    var failed = 0
    var firstError: String?
}

@MainActor
enum TrainerSender {
    static func send(_ items: [TrainerSendItem], stale: [(key: String, record: TrainerSentRecord)], client: GarminAccountClient, store: TrainerSendStore, session: GarminSendSession) async -> TrainerSendResult {
        await send(
            items, stale: stale, store: store, canContinue: session.canContinue,
            create: { try await GarminPlannedUpload.createUnscheduled(client: client, body: $0.payload) },
            schedule: { try await GarminPlannedUpload.schedule(client: client, workoutId: $0, day: $1.day) },
            remove: { try await GarminPlannedUpload.delete(client: client, workoutId: $0) }
        )
    }

    static func send(
        _ items: [TrainerSendItem], stale: [(key: String, record: TrainerSentRecord)], store: TrainerSendStore, canContinue: () async -> Bool = { true },
        create: (TrainerSendItem) async throws -> Int64, schedule: (Int64, TrainerSendItem) async throws -> Void = { _, _ in }, remove: (Int64) async throws -> Void
    ) async -> TrainerSendResult {
        var result = TrainerSendResult()
        for entry in stale {
            guard await canContinue() else { return finished(result, store: store) }
            guard !entry.record.isOutsideApp else {
                store.remove(key: entry.key)
                continue
            }
            do {
                try await remove(entry.record.workoutId)
                guard await canContinue() else { return finished(result, store: store) }
                store.remove(key: entry.key)
                result.removed += 1
            } catch {
                result.failed += 1
                if result.firstError == nil { result.firstError = TrainerSendText.errorReason(error) }
            }
        }
        let records = store.records()
        for item in items where TrainerSendBuilder.status(item, records: records) != .current {
            guard await canContinue() else { break }
            let id: Int64
            do {
                id = try await create(item)
            } catch {
                result.failed += 1
                if result.firstError == nil { result.firstError = TrainerSendText.errorReason(error) }
                continue
            }
            store.noteCreated(id, key: item.key)
            guard await canContinue() else {
                await discard(id, key: item.key, store: store, remove: remove)
                break
            }
            do {
                try await schedule(id, item)
            } catch {
                result.failed += 1
                if result.firstError == nil { result.firstError = TrainerSendText.errorReason(error) }
                if await canContinue() {
                    await discard(id, key: item.key, store: store, remove: remove)
                } else {
                    store.leaveCreated(id, key: item.key)
                }
                continue
            }
            guard await canContinue() else {
                store.leaveCreated(id, key: item.key)
                break
            }
            let isRun = item.kind == .run
            store.record(
                TrainerSentRecord(
                    workoutId: id, signature: item.signature, day: item.day.iso, kind: item.kind,
                    title: isRun ? item.title : nil, courseId: item.courseId, courseTargets: item.courseTargets, source: item.source
                ),
                key: item.key
            )
            result.sent += 1
            guard let record = records[item.key], !record.isOutsideApp, record.workoutId != id else { continue }
            let previous = record.workoutId
            store.addOrphan(previous)
            if (try? await remove(previous)) != nil {
                store.clearOrphan(previous)
            }
        }
        return finished(result, store: store)
    }

    private static func discard(_ id: Int64, key: String, store: TrainerSendStore, remove: (Int64) async throws -> Void) async {
        if (try? await remove(id)) != nil {
            store.clearCreated(id, key: key)
        } else {
            store.leaveCreated(id, key: key)
        }
    }

    private static func finished(_ result: TrainerSendResult, store: TrainerSendStore) -> TrainerSendResult {
        CoursedRunStore(defaults: store.defaults).absorb(store.records())
        return result
    }
}
