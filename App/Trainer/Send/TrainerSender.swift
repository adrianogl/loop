import Foundation
import GarminAPI
import TrainingCore

struct TrainerSendResult: Equatable {
    var sent = 0
    var removed = 0
    var failed = 0
    var firstError: String?
}

@MainActor
enum TrainerSender {
    static func send(_ items: [TrainerSendItem], stale: [(key: String, record: TrainerSentRecord)], client: GarminAccountClient, store: TrainerSendStore) async -> TrainerSendResult {
        await send(
            items, stale: stale, store: store,
            create: { try await GarminPlannedUpload.create(client: client, body: $0.payload, day: $0.day) },
            remove: { try await GarminPlannedUpload.delete(client: client, workoutId: $0) }
        )
    }

    static func send(
        _ items: [TrainerSendItem], stale: [(key: String, record: TrainerSentRecord)], store: TrainerSendStore,
        create: (TrainerSendItem) async throws -> Int64, remove: (Int64) async throws -> Void
    ) async -> TrainerSendResult {
        var result = TrainerSendResult()
        for entry in stale {
            do {
                try await remove(entry.record.workoutId)
                store.remove(key: entry.key)
                result.removed += 1
            } catch {
                result.failed += 1
                if result.firstError == nil { result.firstError = TrainerSendText.errorReason(error) }
            }
        }
        let records = store.records()
        for item in items where TrainerSendBuilder.status(item, records: records) != .current {
            let id: Int64
            do {
                id = try await create(item)
            } catch {
                result.failed += 1
                if result.firstError == nil { result.firstError = TrainerSendText.errorReason(error) }
                continue
            }
            let isRun = item.kind == .run
            store.record(
                TrainerSentRecord(
                    workoutId: id, signature: item.signature, day: item.day.iso, kind: item.kind, heatShare: isRun ? 0 : nil,
                    title: isRun ? item.title : nil, courseId: item.courseId, courseTargets: item.courseTargets
                ),
                key: item.key
            )
            result.sent += 1
            guard let previous = records[item.key]?.workoutId, previous != id else { continue }
            store.addOrphan(previous)
            if (try? await remove(previous)) != nil {
                store.clearOrphan(previous)
            }
        }
        IncludedHeatStore(defaults: store.defaults).absorb(store.records())
        CoursedRunStore(defaults: store.defaults).absorb(store.records())
        return result
    }
}
