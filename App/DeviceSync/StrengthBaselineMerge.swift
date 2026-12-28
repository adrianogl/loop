import Foundation

enum StrengthBaselineMerge {
    static func merged(local: Data, remote: Data, key: String, remoteWins: Bool) -> Data {
        switch key {
        case ClaudeConstants.storeKey: merged(local, remote, remoteWins: remoteWins, combine: claude)
        case TrainerStrengthConstants.prefsKey: merged(local, remote, remoteWins: remoteWins, combine: preferences)
        default: remoteWins ? remote : local
        }
    }

    private static func merged<Value: Codable & Equatable>(_ local: Data, _ remote: Data, remoteWins: Bool, combine: (Value, Value) -> Value) -> Data {
        let decoder = JSONDecoder()
        guard let theirs = try? decoder.decode(Value.self, from: remote) else { return local }
        guard let mine = try? decoder.decode(Value.self, from: local) else { return remote }
        let result = remoteWins ? combine(theirs, mine) : combine(mine, theirs)
        if result == theirs { return remote }
        if result == mine { return local }
        return (try? JSONEncoder().encode(result)) ?? (remoteWins ? remote : local)
    }

    private static func claude(_ winner: [String: ClaudeStoredWorkout], _ other: [String: ClaudeStoredWorkout]) -> [String: ClaudeStoredWorkout] {
        winner.merging(other) { kept, _ in kept }
    }

    private static func preferences(_ winner: TrainerStrengthPrefs, _ other: TrainerStrengthPrefs) -> TrainerStrengthPrefs {
        TrainerStrengthPrefs(
            pain: winner.pain.union(other.pain),
            painMarkedAt: [winner.painMarkedAt, other.painMarkedAt].compactMap { $0 }.max(),
            swaps: winner.swaps.merging(other.swaps) { kept, added in kept.merging(added) { own, _ in own } },
            keptOriginal: winner.keptOriginal.union(other.keptOriginal),
            homeEquipment: winner.homeEquipment ?? other.homeEquipment
        )
    }
}
