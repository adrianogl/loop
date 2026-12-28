import Insights
import LoopCore

enum TrainerWeekPaneText {
    static func rows(
        _ entries: [TrainerWeekEntry], selected: TrainerRoute?, today: Day, difficulty: TrainerWeekDifficulty?, previews: [String: TrainerWeekStrengthPreview] = [:]
    ) -> [TrainerWeekPaneRow] {
        let rows = entries.map { row($0, selected: selected, today: today, difficulty: difficulty, preview: previews[$0.id]) }
        return rows.indices.map { index in
            guard index > 0, rows[index - 1].isHighlighted else { return rows[index] }
            var row = rows[index]
            row.content = hidingTopLine(row.content)
            return row
        }
    }

    static func route(_ entry: TrainerWeekEntry) -> TrainerRoute {
        switch entry {
        case .workout(.planned(let row)): .day(row.id)
        case .workout(.plannedDone(let row, let runs)): runs.first.map { .workout($0.activityId) } ?? .day(row.id)
        case .workout(.done(let run)): .workout(run.activityId)
        case .strength(let strength): TrainerWeekEntries.route(strength)
        }
    }

    static func row(
        _ entry: TrainerWeekEntry, selected: TrainerRoute?, today: Day, difficulty: TrainerWeekDifficulty?, preview: TrainerWeekStrengthPreview? = nil
    ) -> TrainerWeekPaneRow {
        let content: TrainerWeekLaneContent = switch entry {
        case .workout(.planned(let row)): .workout(TrainerWeekBoardText.lane(row, runs: [], today: today, difficulty: difficulty))
        case .workout(.plannedDone(let row, let runs)): .workout(TrainerWeekBoardText.lane(row, runs: runs, today: today, difficulty: difficulty))
        case .workout(.done(let run)): .workout(TrainerWeekBoardText.extraLane(run, today: today))
        case .strength(let strength): .strength(TrainerWeekBoardText.strengthLane(strength, today: today, preview: preview))
        }
        return TrainerWeekPaneRow(
            id: entry.id, route: selected == nil ? pushedRoute(entry) : route(entry), content: content, isSelected: selected.map { matches(entry, $0) }
        )
    }

    static func matches(_ entry: TrainerWeekEntry, _ route: TrainerRoute) -> Bool {
        switch (entry, route) {
        case (.workout(let item), .day(let iso)): item.rowId == iso
        case (.workout(let item), .workout(let id)): item.activityIds.contains(id)
        case (.strength(let strength), .workout(let id)): strength.activity?.activityId == id
        case (.strength(let strength), .strengthDay(let iso, let id)): strength.dayIso == iso && strength.line?.id == id
        default: false
        }
    }

    private static func pushedRoute(_ entry: TrainerWeekEntry) -> TrainerRoute {
        guard case .workout(.plannedDone(let row, _)) = entry else { return route(entry) }
        return .day(row.id)
    }

    private static func hidingTopLine(_ content: TrainerWeekLaneContent) -> TrainerWeekLaneContent {
        switch content {
        case .workout(var lane):
            lane.hidesTopLine = true
            return .workout(lane)
        case .strength(var lane):
            lane.hidesTopLine = true
            return .strength(lane)
        }
    }
}
