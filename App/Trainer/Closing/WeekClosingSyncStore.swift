import Foundation
import RemoteSync

struct WeekClosingSyncStore: RemoteBlobStore {
    let kind = RemoteRecordKind.preference
    let store: WeekClosingStore
    nonisolated(unsafe) let defaults: UserDefaults

    private typealias C = WeekClosingConstants

    private var stamps: SyncDocumentStamp {
        SyncDocumentStamp(defaults: defaults, syncedKey: C.syncedStampKey, documentKey: C.documentStampKey)
    }

    private var shared: [WeekClosing] {
        store.document().weeks.filter(\.isShareable)
    }

    func handles(_ id: String) -> Bool {
        id == C.blobId
    }

    func pendingBlobs() -> [RemoteBlob] {
        let weeks = shared
        guard let newest = weeks.map(\.updatedAt).max(), let stamp = stamps.pendingStamp(newestEntry: newest),
              let data = WeekClosingStore.encode(WeekClosingDocument(weeks: weeks)) else { return [] }
        return [RemoteBlob(id: C.blobId, data: data, updatedAt: stamp)]
    }

    func markBlobsPushed(_ blobs: [RemoteBlob]) {
        guard let blob = blobs.first(where: { $0.id == C.blobId }) else { return }
        stamps.markPushed(blob.updatedAt)
    }

    func apply(_ blob: RemoteBlob) -> Bool {
        guard blob.id == C.blobId, let remote = try? JSONDecoder().decode(WeekClosingDocument.self, from: blob.data) else { return false }
        let changed = store.merge(remote)
        stamps.reconcile(remote: remote.weeks, local: shared, remoteStamp: blob.updatedAt)
        return changed
    }
}
