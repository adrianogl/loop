import Foundation
import Insights
import Storage
import TrainingCore

struct IncludedHeatStore {
    var defaults: UserDefaults = AccountScope.current.defaults

    func all() -> [Day: IncludedHeat] {
        guard let data = defaults.data(forKey: TrainerSendConstants.includedHeatKey),
              let stored = try? JSONDecoder().decode([String: IncludedHeat].self, from: data) else { return [:] }
        return Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in Day(iso: key).map { ($0, value) } })
    }

    func absorb(_ records: [String: TrainerSentRecord]) {
        var stored = Dictionary(uniqueKeysWithValues: all().map { ($0.key.iso, $0.value) })
        var changed = false
        for (key, record) in records where key.hasPrefix(TrainerSendConstants.runKeyPrefix) && record.kind == .run {
            guard let share = record.heatShare, let title = record.title else { continue }
            let heat = IncludedHeat(share: share, title: title)
            guard stored[record.day] != heat else { continue }
            stored[record.day] = heat
            changed = true
        }
        guard changed, let data = try? JSONEncoder().encode(stored) else { return }
        defaults.set(data, forKey: TrainerSendConstants.includedHeatKey)
    }

    static func byActivity(_ records: [ActivityRecord], heat: [Day: IncludedHeat]) -> [Int64: Double] {
        guard !heat.isEmpty else { return [:] }
        var result: [Int64: Double] = [:]
        var used: Set<Day> = []
        for record in records.filter({ ActivityTypeKey.isRun($0.typeKey) }).sorted(by: { $0.start < $1.start }) {
            let day = WorkoutAnalysisContext.day(record)
            guard !used.contains(day), let included = heat[day], let name = record.workoutName,
                  WorkoutTitle.comparisonKey(name) == WorkoutTitle.comparisonKey(included.title) else { continue }
            used.insert(day)
            if included.share > 0 { result[record.activityId] = included.share }
        }
        return result
    }
}
