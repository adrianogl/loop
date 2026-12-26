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

    static func row(_ item: TrainerWeekItem, selected: TrainerRoute, today: Day, difficulty: TrainerWeekDifficulty?) -> TrainerWeekPaneRow {
        switch item {
        case .planned(let row):
            return planned(item, row: row, runs: [], route: .day(row.id), selected: selected, today: today, difficulty: difficulty)
        case .plannedDone(let row, let runs):
            let route = runs.first.map { TrainerRoute.workout($0.activityId) } ?? .day(row.id)
            return planned(item, row: row, runs: runs, route: route, selected: selected, today: today, difficulty: difficulty)
        case .done(let run):
            let route = TrainerRoute.workout(run.activityId)
            return TrainerWeekPaneRow(id: item.id, route: route, lane: TrainerWeekBoardText.extraLane(run, today: today), isSelected: selected == route)
        }
    }

    private static func planned(
        _ item: TrainerWeekItem, row: TrainerDayRow, runs: [WorkoutRowData], route: TrainerRoute, selected: TrainerRoute, today: Day,
        difficulty: TrainerWeekDifficulty?
    ) -> TrainerWeekPaneRow {
        TrainerWeekPaneRow(
            id: item.id, route: route, lane: TrainerWeekBoardText.lane(row, runs: runs, today: today, difficulty: difficulty),
            isSelected: selected == .day(row.id) || runs.contains { selected == .workout($0.activityId) }
        )
    }
}
