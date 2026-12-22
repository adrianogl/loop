import LoopCore
import SwiftUI

enum TrainerWeekPaneText {
    private typealias C = TrainerWeekPaneConstants

    static func row(_ item: TrainerWeekItem, selected: TrainerRoute, today: Day) -> TrainerWeekPaneRow {
        switch item {
        case .planned(let row):
            return planned(item, row: row, runs: [], route: .day(row.id), selected: selected, today: today)
        case .plannedDone(let row, let runs):
            return planned(item, row: row, runs: runs, route: runs.first.map { .workout($0.activityId) } ?? .day(row.id), selected: selected, today: today)
        case .done(let run):
            return TrainerWeekPaneRow(
                id: item.id, route: .workout(run.activityId), day: day(run.dayIso), title: Text(run.title),
                distance: run.kilometers.map { TrainerText.distance($0 * TrainerConstants.metersPerKilometer) },
                score: run.score, status: nil, isSelected: selected == .workout(run.activityId)
            )
        }
    }

    private static func planned(
        _ item: TrainerWeekItem, row: TrainerDayRow, runs: [WorkoutRowData], route: TrainerRoute, selected: TrainerRoute, today: Day
    ) -> TrainerWeekPaneRow {
        let lane = TrainerWeekBoardText.lane(row, runs: runs, today: today, difficulty: nil)
        let score = runs.compactMap(\.score).first
        return TrainerWeekPaneRow(
            id: item.id, route: route, day: day(row.id), title: lane.title, distance: lane.meters.map(TrainerText.distance),
            score: score, status: score == nil ? lane.status : nil,
            isSelected: selected == .day(row.id) || runs.contains { selected == .workout($0.activityId) }
        )
    }

    private static func day(_ iso: String) -> String {
        Day(iso: iso).map { String(format: C.dayFormat, TrainerText.weekdayShort($0), $0.day) } ?? iso
    }
}
