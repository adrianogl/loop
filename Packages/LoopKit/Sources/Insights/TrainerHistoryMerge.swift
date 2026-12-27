import Foundation

extension TrainerHistory {
    public func completed(with longer: TrainerHistory) -> TrainerHistory {
        let recentRuns = Set(runs.map(\.activityId))
        let recentStrength = Set(strength.map(\.activityId))
        var result = self
        result.runs = longer.runs.filter { !recentRuns.contains($0.activityId) } + runs
        result.strength = longer.strength.filter { !recentStrength.contains($0.activityId) } + strength
        result.readiness = longer.readiness.merging(readiness) { _, new in new }
        result.predictionSeries = longer.predictionSeries.merging(predictionSeries) { _, new in new }
        result.sleepSeconds = longer.sleepSeconds.merging(sleepSeconds) { _, new in new }
        return result
    }
}
