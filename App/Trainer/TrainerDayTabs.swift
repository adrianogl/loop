import Foundation

enum TrainerDayTabs {
    static func state(hasPlan: Bool, runs: [TrainerDayRun], plannedRunId: Int64?, requested: TrainerDayTab, activityId: Int64?) -> TrainerDayTabState {
        let doneEnabled = !runs.isEmpty
        let tab: TrainerDayTab = switch requested {
        case .done: doneEnabled || !hasPlan ? .done : .planned
        case .planned: hasPlan || !doneEnabled ? .planned : .done
        }
        let ids = Set(runs.map(\.activityId))
        let preferred = [activityId, plannedRunId].compactMap { $0 }.first(where: ids.contains)
        return TrainerDayTabState(
            tab: tab,
            plannedEnabled: hasPlan,
            doneEnabled: doneEnabled,
            activityId: preferred ?? runs.max { $0.meters < $1.meters }?.activityId,
            runs: runs
        )
    }

    static func opensDay(isRun: Bool, hasPlan: Bool) -> Bool {
        isRun && hasPlan
    }

    static func run(_ row: WorkoutRowData) -> TrainerDayRun {
        let parts = [row.distanceText, row.durationText].compactMap { $0 }
        return TrainerDayRun(
            activityId: row.activityId,
            meters: (row.kilometers ?? 0) * WorkoutConstants.metersPerKilometer,
            label: parts.isEmpty ? row.title : parts.joined(separator: TrainerDayScreenText.runSeparator)
        )
    }
}
