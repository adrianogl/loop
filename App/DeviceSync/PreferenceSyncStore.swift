import CryptoKit
import Foundation
import RemoteSync

struct PreferenceSyncStore: RemoteBlobStore {
    let kind = RemoteRecordKind.preference
    nonisolated(unsafe) let defaults: UserDefaults
    let now: @Sendable () -> Date
    let isPhone: Bool

    private static let lock = NSLock()
    private typealias C = DeviceSyncConstants

    init(defaults: UserDefaults = AccountScope.current.defaults, now: @escaping @Sendable () -> Date = { .now }, isPhone: Bool = true) {
        self.defaults = defaults
        self.isPhone = isPhone
        self.now = now
    }

    func registerBaselines() {
        Self.lock.withLock {
            var state = loadState()
            for id in C.baselineKeys where state[id] == nil {
                let data = encoded(defaults.object(forKey: id))
                state[id] = PreferenceSyncEntry(digest: data.map(Self.digest) ?? "", updatedAt: baseline, pending: data != nil)
            }
            saveState(state)
        }
    }

    func pendingBlobs() -> [RemoteBlob] {
        Self.lock.withLock {
            var state = loadState()
            let stamp = Date(timeIntervalSince1970: Double(RemoteTimestamp.milliseconds(now())) / 1_000)
            var blobs: [RemoteBlob] = []
            for id in trackedIds() {
                guard let data = encoded(defaults.object(forKey: id)) else { continue }
                let digest = Self.digest(data)
                if state[id]?.digest != digest {
                    let isBaseline = state[id] == nil && C.baselineKeys.contains(id)
                    state[id] = PreferenceSyncEntry(
                        digest: digest, updatedAt: isBaseline ? baseline : stamp, pending: true, published: state[id]?.published, joined: state[id]?.joined
                    )
                }
                if let entry = state[id], entry.pending {
                    let joined = entry.joined == true ? encoded(defaults.object(forKey: id), joined: true) : nil
                    blobs.append(RemoteBlob(id: id, data: joined ?? data, updatedAt: entry.updatedAt))
                }
            }
            saveState(state)
            return blobs
        }
    }

    func markBlobsPushed(_ blobs: [RemoteBlob]) {
        Self.lock.withLock {
            var state = loadState()
            for blob in blobs where state[blob.id]?.updatedAt == blob.updatedAt {
                state[blob.id]?.pending = false
            }
            saveState(state)
        }
    }

    func apply(_ blob: RemoteBlob) -> Bool {
        Self.lock.withLock {
            var state = loadState()
            guard isTracked(blob.id), let value = decoded(blob.data) else { return false }
            if C.unionKeys.contains(blob.id), let remote = value as? [Any] {
                return applyUnion(remote, blob: blob, state: &state)
            }
            if C.earliestKeys.contains(blob.id), let remote = value as? String {
                return applyChosen(remote, choose: min, blob: blob, state: &state)
            }
            if C.latestKeys.contains(blob.id), let remote = value as? String {
                return applyChosen(remote, choose: max, blob: blob, state: &state)
            }
            if C.baselineKeys.contains(blob.id), let remote = value as? Data {
                return applyBaseline(remote, blob: blob, state: &state)
            }
            if let local = state[blob.id], RemoteTimestamp.milliseconds(local.updatedAt) >= RemoteTimestamp.milliseconds(blob.updatedAt) {
                return false
            }
            defaults.set(value, forKey: blob.id)
            let digest = encoded(defaults.object(forKey: blob.id)).map(Self.digest) ?? ""
            state[blob.id] = PreferenceSyncEntry(digest: digest, updatedAt: blob.updatedAt, pending: false)
            saveState(state)
            return true
        }
    }

    private var baseline: Date { isPhone ? C.phoneBaseline : C.otherBaseline }

    private func applyBaseline(_ remote: Data, blob: RemoteBlob, state: inout [String: PreferenceSyncEntry]) -> Bool {
        let local = defaults.data(forKey: blob.id)
        let entry = state[blob.id]
        let localStamp = entry?.updatedAt ?? baseline
        let remoteDigest = encoded(remote).map(Self.digest) ?? ""
        let localDigest = local.flatMap { encoded($0) }.map(Self.digest) ?? ""
        let remoteJoined = isJoined(blob.data)
        let isNewer = RemoteTimestamp.milliseconds(blob.updatedAt) > RemoteTimestamp.milliseconds(localStamp)
        if let entry, blob.updatedAt == localStamp, remoteDigest == entry.digest, !remoteJoined || entry.joined == true {
            state[blob.id]?.published = true
            saveState(state)
            return false
        }
        if remoteJoined, entry?.joined == true || entry?.published == true, !isNewer || entry?.digest == localDigest {
            guard isNewer else { return false }
            defaults.set(remote, forKey: blob.id)
            state[blob.id] = PreferenceSyncEntry(digest: remoteDigest, updatedAt: blob.updatedAt, pending: false, published: true, joined: true)
            saveState(state)
            return remote != local
        }
        let editedNow = entry.map { $0.digest != localDigest } ?? false
        let result = local.map { StrengthBaselineMerge.merged(local: $0, remote: remote, key: blob.id, remoteWins: isNewer && !editedNow) } ?? remote
        let settled = result == remote && remoteJoined
        let stamp = Date(timeIntervalSince1970: Double(RemoteTimestamp.milliseconds(now())) / 1_000)
        defaults.set(result, forKey: blob.id)
        state[blob.id] = PreferenceSyncEntry(
            digest: encoded(result).map(Self.digest) ?? "",
            updatedAt: settled ? blob.updatedAt : max(stamp, localStamp.addingTimeInterval(C.stampStep), blob.updatedAt.addingTimeInterval(C.stampStep)),
            pending: !settled, published: true, joined: true
        )
        saveState(state)
        return result != local
    }

    private func isJoined(_ data: Data) -> Bool {
        let plist = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any]
        return plist?[C.plistJoinedKey] as? Bool == true
    }

    private func applyChosen(_ remote: String, choose: (String, String) -> String, blob: RemoteBlob, state: inout [String: PreferenceSyncEntry]) -> Bool {
        let local = defaults.string(forKey: blob.id)
        let chosen = choose(local ?? remote, remote)
        let matchesRemote = chosen == remote
        defaults.set(chosen, forKey: blob.id)
        let digest = encoded(chosen).map(Self.digest) ?? ""
        let stamp = Date(timeIntervalSince1970: Double(RemoteTimestamp.milliseconds(now())) / 1_000)
        state[blob.id] = PreferenceSyncEntry(digest: digest, updatedAt: matchesRemote ? blob.updatedAt : max(stamp, blob.updatedAt.addingTimeInterval(C.stampStep)), pending: !matchesRemote)
        saveState(state)
        return chosen != local
    }

    private func applyUnion(_ remote: [Any], blob: RemoteBlob, state: inout [String: PreferenceSyncEntry]) -> Bool {
        let local = defaults.array(forKey: blob.id) ?? []
        let merged = NSMutableOrderedSet(array: local)
        merged.addObjects(from: remote)
        let values = merged.array
        guard !(values as NSArray).isEqual(to: local) else { return false }
        defaults.set(values, forKey: blob.id)
        let digest = encoded(defaults.object(forKey: blob.id)).map(Self.digest) ?? ""
        let matchesRemote = (values as NSArray).isEqual(to: remote)
        let stamp = Date(timeIntervalSince1970: Double(RemoteTimestamp.milliseconds(now())) / 1_000)
        state[blob.id] = PreferenceSyncEntry(digest: digest, updatedAt: matchesRemote ? blob.updatedAt : max(stamp, blob.updatedAt), pending: !matchesRemote)
        saveState(state)
        return true
    }

    func handles(_ id: String) -> Bool {
        isTracked(id)
    }

    private func trackedIds() -> [String] {
        let prefixed = defaults.dictionaryRepresentation().keys.filter { key in C.trackedPrefixes.contains { key.hasPrefix($0) } }
        return C.trackedKeys + prefixed.sorted()
    }

    private func isTracked(_ id: String) -> Bool {
        C.trackedKeys.contains(id) || C.trackedPrefixes.contains { id.hasPrefix($0) }
    }

    private func encoded(_ value: Any?, joined: Bool = false) -> Data? {
        guard let value else { return nil }
        let plist: [String: Any] = joined ? [C.plistValueKey: value, C.plistJoinedKey: true] : [C.plistValueKey: value]
        return try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
    }

    private func decoded(_ data: Data) -> Any? {
        let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return (plist as? [String: Any])?[C.plistValueKey]
    }

    private func loadState() -> [String: PreferenceSyncEntry] {
        defaults.data(forKey: C.preferenceStateKey).flatMap { try? JSONDecoder().decode([String: PreferenceSyncEntry].self, from: $0) } ?? [:]
    }

    private func saveState(_ state: [String: PreferenceSyncEntry]) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: C.preferenceStateKey)
    }

    private static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
