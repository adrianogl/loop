import Foundation

struct DetailedNarrativeStore {
    let texts: GeneratedTextStore

    private typealias C = DetailedNarrativeConstants
    private var defaults: UserDefaults { texts.defaults }

    init(defaults: UserDefaults = AccountScope.current.defaults) {
        texts = GeneratedTextStore(defaults: defaults)
    }

    func narrative(_ activityId: Int64) -> DetailedNarrative? {
        texts.text(for: Self.key(activityId)).flatMap { try? JSONDecoder().decode(DetailedNarrative.self, from: Data($0.utf8)) }
    }

    func save(_ narrative: DetailedNarrative, for activityId: Int64) {
        guard let data = try? JSONEncoder().encode(narrative), let text = String(data: data, encoding: .utf8) else { return }
        texts.save(text, for: Self.key(activityId))
        setAttempts(0, for: activityId)
    }

    func attempts(_ activityId: Int64) -> Int {
        allAttempts["\(activityId)"] ?? 0
    }

    func setAttempts(_ count: Int, for activityId: Int64) {
        var all = allAttempts
        all["\(activityId)"] = count > 0 ? count : nil
        defaults.set(all, forKey: C.attemptsKey)
    }

    func wait(backfill: Bool, now: Date) -> DetailedNarrativeWait? {
        stored(.all, now: now) ?? stored(backfill ? .backfill : .recent, now: now)
    }

    func setWait(_ wait: DetailedNarrativeWait, scope: DetailedNarrativeScope) {
        defaults.set(try? JSONEncoder().encode(wait), forKey: C.waitKeyPrefix + scope.rawValue)
    }

    private func stored(_ scope: DetailedNarrativeScope, now: Date) -> DetailedNarrativeWait? {
        defaults.data(forKey: C.waitKeyPrefix + scope.rawValue)
            .flatMap { try? JSONDecoder().decode(DetailedNarrativeWait.self, from: $0) }
            .flatMap { $0.until > now ? $0 : nil }
    }

    private var allAttempts: [String: Int] {
        (defaults.dictionary(forKey: C.attemptsKey) as? [String: Int]) ?? [:]
    }

    static func key(_ activityId: Int64) -> [String] {
        [C.storeKey, "\(activityId)"]
    }
}
