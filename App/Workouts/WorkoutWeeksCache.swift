import Foundation
import Insights
import Storage
import LoopCore

final class WorkoutWeeksCache {
    private var signature: Int?
    private var races: RaceIndex?
    private var weeks: [WorkoutWeek] = []

    func weeks(records: [ActivityRecord], goals: [GoalSnapshot] = [], races: RaceIndex = RaceIndex()) -> [WorkoutWeek] {
        let current = Self.signature(records, goals: goals)
        if current != signature || races != self.races {
            weeks = PerformanceTrace.measure("semanas da lista") { WorkoutListModel.weeks(records: records, goals: goals, races: races) }
            signature = current
            self.races = races
        }
        return weeks
    }

    static func signature(_ records: [ActivityRecord], goals: [GoalSnapshot] = []) -> Int {
        var hasher = Hasher()
        hasher.combine(records.count)
        hasher.combine(goals.map(\.id))
        for record in records {
            hasher.combine(record.activityId)
            hasher.combine(record.updatedAt)
            hasher.combine(record.scoreValue)
            hasher.combine(record.processingVersion)
            hasher.combine(record.bestEffortsVersion)
        }
        return hasher.finalize()
    }
}
