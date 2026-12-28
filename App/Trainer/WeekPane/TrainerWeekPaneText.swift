import Insights
import LoopCore

enum TrainerWeekPaneText {
    static func rows(_ items: [TrainerWeekItem], selected: TrainerRoute, today: Day, difficulty: TrainerWeekDifficulty?) -> [TrainerWeekPaneRow] {
        let rows = items.map { row($0, selected: selected, today: today, difficulty: difficulty) }
        return rows.indices.map { index in
            guard index > 0, rows[index - 1].isSelected else { return rows[index] }
            var lane = rows[index].lane
            lane.hidesTopLine = true
            return TrainerWeekPaneRow(id: rows[index].id, route: rows[index].route, lane: lane, isSelected: rows[index].isSelected)
        }
    }

    static func route(_ item: TrainerWeekItem) -> TrainerRoute {
        switch item {
        case .planned(let row): .day(row.id)
        case .plannedDone(let row, let runs): runs.first.map { .workout($0.activityId) } ?? .day(row.id)
        case .done(let run): .workout(run.activityId)
        }
    }

    static func row(_ item: TrainerWeekItem, selected: TrainerRoute, today: Day, difficulty: TrainerWeekDifficulty?) -> TrainerWeekPaneRow {
        let lane = switch item {
        case .planned(let row): TrainerWeekBoardText.lane(row, runs: [], today: today, difficulty: difficulty)
        case .plannedDone(let row, let runs): TrainerWeekBoardText.lane(row, runs: runs, today: today, difficulty: difficulty)
        case .done(let run): TrainerWeekBoardText.extraLane(run, today: today)
        }
        return TrainerWeekPaneRow(id: item.id, route: route(item), lane: lane, isSelected: isSelected(item, selected: selected))
    }

    private static func isSelected(_ item: TrainerWeekItem, selected: TrainerRoute) -> Bool {
        switch selected {
        case .day(let iso): item.rowId == iso
        case .workout(let id): item.activityIds.contains(id)
        default: false
        }
    }
}
