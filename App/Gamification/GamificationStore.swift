import Foundation
import Insights
import LoopCore

struct GamificationStore: @unchecked Sendable {
    var defaults: UserDefaults = AccountScope.current.defaults

    private typealias C = GamificationConstants

    func weeks() -> [PlanStreakWeek] {
        let decoder = JSONDecoder()
        let items = strings(C.weeksDefaultsKey).compactMap { $0.data(using: .utf8).flatMap { try? decoder.decode(PlanStreakWeek.self, from: $0) } }
        return PlanStreak.merged(items, with: [])
    }

    func saveWeeks(_ weeks: [PlanStreakWeek]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let values = weeks.compactMap { (try? encoder.encode($0)).flatMap { String(data: $0, encoding: .utf8) } }
        guard values != strings(C.weeksDefaultsKey) else { return }
        defaults.set(values, forKey: C.weeksDefaultsKey)
    }

    func badges() -> [PlanBadgeEarned] {
        PlanBadges.decoded(strings(C.badgesDefaultsKey))
    }

    func addBadges(_ badges: [PlanBadgeEarned]) {
        let added = badges.compactMap(PlanBadges.encoded)
        guard !added.isEmpty else { return }
        defaults.set(strings(C.badgesDefaultsKey) + added, forKey: C.badgesDefaultsKey)
    }

    func challenges() -> Set<String> {
        Set(strings(C.challengesDefaultsKey))
    }

    func saveChallenges(_ keys: Set<String>) {
        guard keys != challenges() else { return }
        defaults.set(keys.sorted(), forKey: C.challengesDefaultsKey)
    }

    func challengeWeeks() -> [PhaseChallengeWeek] {
        let decoder = JSONDecoder()
        let items = strings(C.challengeWeeksDefaultsKey).compactMap { $0.data(using: .utf8).flatMap { try? decoder.decode(PhaseChallengeWeek.self, from: $0) } }
        return PhaseChallengeHistory.merged(items)
    }

    func saveChallengeWeeks(_ weeks: [PhaseChallengeWeek]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let values = weeks.compactMap { (try? encoder.encode($0)).flatMap { String(data: $0, encoding: .utf8) } }
        guard values != strings(C.challengeWeeksDefaultsKey) else { return }
        defaults.set(values, forKey: C.challengeWeeksDefaultsKey)
    }

    func analyses() -> [PlanRunAnalysis] {
        PlanRunAnalyses.decoded(strings(C.analysesDefaultsKey))
    }

    func saveAnalyses(_ items: [PlanRunAnalysis]) {
        let values = PlanRunAnalyses.encoded(items)
        guard values != strings(C.analysesDefaultsKey) else { return }
        defaults.set(values, forKey: C.analysesDefaultsKey)
    }

    func ceilings() -> [Day: PlanHeartRateCeiling] {
        PlanRunAnalyses.ceilings(strings(C.ceilingsDefaultsKey))
    }

    func saveCeilings(_ ceilings: [Day: PlanHeartRateCeiling]) {
        let values = PlanRunAnalyses.ceilingEntries(ceilings)
        guard values != strings(C.ceilingsDefaultsKey) else { return }
        defaults.set(values, forKey: C.ceilingsDefaultsKey)
    }

    private func strings(_ key: String) -> [String] {
        defaults.stringArray(forKey: key) ?? []
    }
}
