import Foundation
import RemoteSync

struct WeeklyEmailSyncStore: RemoteBlobStore {
    let kind = RemoteRecordKind.preference
    nonisolated(unsafe) let defaults: UserDefaults

    private typealias C = WeeklyPublishConstants

    private var preference: WeeklyEmailPreference { WeeklyEmailPreference(defaults: defaults) }

    func handles(_ id: String) -> Bool {
        id == C.emailBlobId
    }

    func pendingBlobs() -> [RemoteBlob] {
        guard let stamp = preference.updatedAt else { return [] }
        if let synced = defaults.object(forKey: C.emailSyncedKey) as? Date, synced >= stamp { return [] }
        return [RemoteBlob(id: C.emailBlobId, data: Data(String(preference.isEnabled).utf8), updatedAt: stamp)]
    }

    func markBlobsPushed(_ blobs: [RemoteBlob]) {
        guard let blob = blobs.first(where: { $0.id == C.emailBlobId }) else { return }
        defaults.set(blob.updatedAt, forKey: C.emailSyncedKey)
    }

    func apply(_ blob: RemoteBlob) -> Bool {
        guard blob.id == C.emailBlobId, let text = String(data: blob.data, encoding: .utf8) else { return false }
        if let local = preference.updatedAt, local >= blob.updatedAt { return false }
        defaults.set(text.trimmingCharacters(in: .whitespacesAndNewlines) == String(true), forKey: C.emailKey)
        defaults.set(blob.updatedAt, forKey: C.emailStampKey)
        defaults.set(blob.updatedAt, forKey: C.emailSyncedKey)
        return true
    }
}
