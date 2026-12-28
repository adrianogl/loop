import Foundation
import Insights
import LoopCore

enum WeekClosingRowsBuilder {
    private typealias T = WeekClosingText
    private typealias B = WeeklyEmailClosedBuilder

    static func rows(_ closing: WeekClosing, group: TrainerWeekGroup?, done: [WorkoutRowData], today: Day) -> WeekClosingRows {
        let items = TrainerWeekItems.items(rows: group?.rows ?? [], done: done)
        let days = closing.payload.closed.days.compactMap { item in Day(iso: item.day).map { (day: $0, item: item) } }
        let runs = days.map { entry in
            run(entry.item, day: entry.day, data: closing.days.first { $0.day == entry.item.day }, items: items, done: done, today: today)
        }
        let activities = done.filter(\.isStrength).compactMap { row in
            Day(iso: row.dayIso).map { WeeklyStrengthActivity(day: $0, seconds: nil, heartRate: nil, activityId: row.activityId) }
        }
        let sessions = closing.payload.closed.strengthDays
        let planned = sessions.map { WeeklyStrengthPlanned(day: Day(iso: $0.day) ?? today, source: .trainer, title: $0.title) }
        let matches = B.match(planned, activities)
        let strength = sessions.indices.map { index in
            strengthRow(sessions[index], id: index, day: planned[index].day, activityId: matches[index]?.activityId, items: items, today: today)
        }
        let shown = Set(runs.compactMap(\.route) + strength.compactMap(\.route))
        let covered = Set(items.flatMap { item -> [Int64] in
            guard case .plannedDone(_, let runs) = item else { return [] }
            return runs.map(\.activityId)
        })
        let extras = done.filter { !covered.contains($0.activityId) && !shown.contains(.workout($0.activityId)) }
        return WeekClosingRows(runs: runs, strength: strength, extras: extras)
    }

    private static func run(
        _ item: WeeklyEmailClosedDay, day: Day, data: WeekClosingDay?, items: [TrainerWeekItem], done: [WorkoutRowData], today: Day
    ) -> WeekClosingRunRow {
        let row = items.lazy.compactMap { item -> TrainerDayRow? in
            switch item {
            case .planned(let row), .plannedDone(let row, _): row.workout.day == day ? row : nil
            case .done: nil
            }
        }.first
        let runs = done.filter { $0.dayIso == item.day && !$0.isStrength }
        let main = runs.max { ($0.kilometers ?? 0) < ($1.kilometers ?? 0) }
        let isMissing = item.done == nil && item.planned != nil
        return WeekClosingRunRow(
            day: day,
            title: T.title(item, run: main),
            isRest: item.status == .off,
            load: load(data, isMissing: isMissing),
            zone: data?.zone,
            planned: T.planned(item, kilometers: data?.plannedKm),
            done: T.done(item, isPast: day < today),
            doneTone: tone(item, isPast: day < today),
            kilometers: data?.doneKm.flatMap { $0 > 0 ? $0 : nil } ?? data?.plannedKm,
            isPending: isMissing,
            score: item.score,
            note: row.flatMap { T.note($0, runs: runs) },
            route: route(row: row, day: item, run: main)
        )
    }

    private static func route(row: TrainerDayRow?, day: WeeklyEmailClosedDay, run: WorkoutRowData?) -> TrainerRoute? {
        if let row, run == nil || row.workout.kind != .off || row.hosted != nil { return .day(row.id) }
        return run.map { .workout($0.activityId) }
    }

    private static func load(_ data: WeekClosingDay?, isMissing: Bool) -> TrainerWeekLaneLoad? {
        guard let data else { return nil }
        if isMissing { return data.plannedLoad.map(TrainerWeekLaneLoad.missed) }
        guard data.plannedLoad != nil || data.doneLoad != nil else { return nil }
        return .done(planned: data.plannedLoad, done: data.doneLoad)
    }

    private static func tone(_ item: WeeklyEmailClosedDay, isPast: Bool) -> TrainerBoardTone {
        switch item.status {
        case .partial, .missed: .attention
        case .upcoming: isPast ? .attention : .dim
        case .done, .extra: .done
        case .off: .dim
        }
    }

    private static func strengthRow(
        _ item: WeeklyEmailStrengthDay, id: Int, day: Day, activityId: Int64?, items: [TrainerWeekItem], today: Day
    ) -> WeekClosingStrengthRow {
        let row = items.contains { item in
            switch item {
            case .planned(let row), .plannedDone(let row, _): row.workout.day == day
            case .done: false
            }
        }
        let isUpcoming = item.upcoming && day >= today
        return WeekClosingStrengthRow(
            id: id, day: day, title: item.title, source: item.source, done: T.strengthDone(item, isUpcoming: isUpcoming),
            tone: item.done != nil ? .done : isUpcoming ? .dim : .attention,
            route: item.done != nil && activityId != nil ? activityId.map(TrainerRoute.workout) : row ? .day(day.iso) : nil
        )
    }
}
