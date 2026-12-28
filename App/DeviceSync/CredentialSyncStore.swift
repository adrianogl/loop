import CryptoKit
import Foundation
import RemoteSync

struct CredentialSyncStore: RemoteBlobStore {
    let kind = RemoteRecordKind.preference
    let id: String
    let tokenStore: any APIKeyStore
    nonisolated(unsafe) let defaults: UserDefaults
    let recoversHistory: Bool
    let isPhone: Bool
    let now: @Sendable () -> Date

    private typealias C = DeviceSyncConstants
    private static let lock = NSLock()

    init(id: String, tokenStore: any APIKeyStore, defaults: UserDefaults, recoversHistory: Bool = false, isPhone: Bool = true, now: @escaping @Sendable () -> Date = { .now }) {
        self.id = id
        self.tokenStore = tokenStore
        self.defaults = defaults
        self.recoversHistory = recoversHistory
        self.isPhone = isPhone
        self.now = now
    }

    func handles(_ id: String) -> Bool {
        id == self.id
    }

    var needsHistory: Bool {
        recoversHistory && !defaults.bool(forKey: C.credentialHistoryPrefix + id)
    }

    func markHistoryRead() {
        Self.lock.withLock {
            guard !isClosed else { return }
            defaults.set(true, forKey: C.credentialHistoryPrefix + id)
        }
    }

    func pendingBlobs() -> [RemoteBlob] {
        Self.lock.withLock {
            guard !isClosed else { return [] }
            let token = ((try? tokenStore.read()) ?? nil) ?? ""
            let digest = Self.digest(token)
            var entry = loadEntry()
            if token.isEmpty, entry?.pending != true { return [] }
            if !token.isEmpty, entry?.digest != digest {
                let isInherited = recoversHistory && entry == nil
                entry = PreferenceSyncEntry(digest: digest, updatedAt: isInherited ? baseline : Self.stamp(now()), pending: true)
                saveEntry(entry)
            }
            guard let entry, entry.pending else { return [] }
            return [RemoteBlob(id: id, data: Data(token.utf8), updatedAt: entry.updatedAt)]
        }
    }

    func markBlobsPushed(_ blobs: [RemoteBlob]) {
        Self.lock.withLock {
            guard var entry = loadEntry(), blobs.contains(where: { $0.id == id && $0.updatedAt == entry.updatedAt }) else { return }
            entry.pending = false
            saveEntry(entry)
        }
    }

    func apply(_ blob: RemoteBlob) -> Bool {
        Self.lock.withLock {
            guard !isClosed, blob.id == id, let token = String(data: blob.data, encoding: .utf8) else { return false }
            if let local = loadEntry(), RemoteTimestamp.milliseconds(local.updatedAt) >= RemoteTimestamp.milliseconds(blob.updatedAt) { return false }
            if token.isEmpty {
                try? tokenStore.delete()
            } else {
                guard (try? tokenStore.save(token)) != nil else { return false }
            }
            saveEntry(PreferenceSyncEntry(digest: Self.digest(token), updatedAt: blob.updatedAt, pending: false))
            return true
        }
    }

    static func recordSignOut(id: String, defaults: UserDefaults, now: Date = .now) {
        recordChange(id: id, token: "", defaults: defaults, now: now)
    }

    static func recordChange(id: String, token: String, defaults: UserDefaults, now: Date) {
        lock.withLock {
            let entry = PreferenceSyncEntry(digest: digest(token), updatedAt: stamp(now), pending: true)
            guard let data = try? JSONEncoder().encode(entry) else { return }
            defaults.set(data, forKey: DeviceSyncConstants.credentialStatePrefix + id)
        }
    }

    static func open(id: String, defaults: UserDefaults) {
        lock.withLock { defaults.removeObject(forKey: C.credentialClosedPrefix + id) }
    }

    static func forgetOnThisDevice(id: String, tokenStore: any APIKeyStore, defaults: UserDefaults) {
        lock.withLock {
            defaults.set(true, forKey: C.credentialClosedPrefix + id)
            try? tokenStore.delete()
            let entry = defaults.data(forKey: C.credentialStatePrefix + id).flatMap { try? JSONDecoder().decode(PreferenceSyncEntry.self, from: $0) }
            let isRemovalPending = entry?.pending == true && entry?.digest == digest("")
            if !isRemovalPending { defaults.removeObject(forKey: C.credentialStatePrefix + id) }
            defaults.removeObject(forKey: C.credentialHistoryPrefix + id)
        }
    }

    private var baseline: Date { isPhone ? C.phoneBaseline : C.otherBaseline }

    private static func stamp(_ date: Date) -> Date {
        Date(timeIntervalSince1970: Double(RemoteTimestamp.milliseconds(date)) / 1_000)
    }

    private var isClosed: Bool {
        defaults.bool(forKey: C.credentialClosedPrefix + id)
    }

    private var stateKey: String {
        DeviceSyncConstants.credentialStatePrefix + id
    }

    private func loadEntry() -> PreferenceSyncEntry? {
        defaults.data(forKey: stateKey).flatMap { try? JSONDecoder().decode(PreferenceSyncEntry.self, from: $0) }
    }

    private func saveEntry(_ entry: PreferenceSyncEntry?) {
        guard let entry, let data = try? JSONEncoder().encode(entry) else { return }
        defaults.set(data, forKey: stateKey)
    }

    private static func digest(_ token: String) -> String {
        SHA256.hash(data: Data(token.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
