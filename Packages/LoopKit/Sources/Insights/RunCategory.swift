import Storage
import WorkoutAnalysis

extension RaceIndex {
    public func category(of activity: ActivityRecord) -> RunCategory {
        if race(for: activity) != nil { return .race }
        return isUnstructured(activity) ? .free : .prescribed
    }

    public func kind(of activity: ActivityRecord, longGoalKm: Double? = nil) -> RunKind {
        classifyRun(activity, longGoalKm: longGoalKm, isRace: isRace(activity))
    }

    public func isFreeRun(_ activity: ActivityRecord) -> Bool {
        isRun(activity) && category(of: activity) == .free
    }

    public func countedScore(_ activity: ActivityRecord) -> Int? {
        isFreeRun(activity) ? nil : activity.scoreValue
    }
}
