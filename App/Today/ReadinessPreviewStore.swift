import Foundation
import Insights
import LoopCore

enum ReadinessPreviewStore {
    static func record(_ summary: TodaySummary, day: Day, defaults: UserDefaults = .standard) {
        guard summary.readinessStage == .preview, let score = summary.readiness?.score else { return }
        let seen = ReadinessPreviewSeen(day: day.iso, score: score, pending: summary.readinessPending ?? [])
        defaults.set(try? JSONEncoder().encode(seen), forKey: AppConstants.readinessPreviewDefaultsKey)
    }

    static func seen(day: Day, defaults: UserDefaults = .standard) -> ReadinessPreviewSeen? {
        guard let data = defaults.data(forKey: AppConstants.readinessPreviewDefaultsKey),
              let seen = try? JSONDecoder().decode(ReadinessPreviewSeen.self, from: data), seen.day == day.iso else { return nil }
        return seen
    }
}
