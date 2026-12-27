import Foundation
import LoopCore

private typealias C = HistoryBadgesConstants
private typealias T = HistoryBadgesText

public enum HistoryBadges {
    public static func board(activities: [HistoryBadgeActivity], stored: [PlanBadgeEarned], today: Day) -> HistoryBadgeBoard {
        let ordered = activities.filter { $0.day <= today }.sorted { $0.start < $1.start }
        let runs = ordered.filter(\.isRun)
        let strength = ordered.filter { !$0.isRun && $0.seconds >= TrainerEngineConstants.strengthMinimumSeconds }
        let longs = runs.filter { reaches($0, C.longMeters) }
        let distance = accumulated(runs) { $0.meters / PlanBadgesConstants.metersPerKilometer }
        let ascent = accumulated(runs, value: \.ascent)
        let streaks = weekStreaks(runs)
        let record = streaks.map(\.length).max() ?? 0
        let current = streaks.last.flatMap { $0.week >= today.isoWeekStart.adding(days: -PlanStreakConstants.daysPerWeek) ? $0.length : nil } ?? 0
        let totals = HistoryBadgeTotals(
            kilometers: Int(distance.last?.total ?? 0), runs: runs.count, longRuns: longs.count, ascent: Int(ascent.last?.total ?? 0),
            strength: strength.count, weeks: current, weeksRecord: record
        )
        var badges = C.distanceKm.map { goal in
            badge(.totalDistance, goal, title: T.kilometers(goal), done: totals.kilometers, by: distance.first { $0.total >= Double(goal) }?.activity)
        }
        badges += C.runCounts.map { goal in
            badge(.runCount, goal, title: T.runs(goal), done: runs.count, by: reached(runs, goal))
        }
        let longest = runs.map(\.meters).max() ?? 0
        badges += C.firstLongs.map { meters in
            let kilometers = Int(meters / PlanBadgesConstants.metersPerKilometer)
            return badge(
                .longRun, kilometers, parameter: "first-\(kilometers)", title: T.firstLongs[meters] ?? "",
                done: Int(longest / PlanBadgesConstants.metersPerKilometer), by: runs.first { reaches($0, meters) }
            )
        }
        badges += C.longCounts.map { goal in
            badge(.longRun, goal, parameter: "count-\(goal)", title: T.longs(goal), done: longs.count, by: reached(longs, goal))
        }
        badges += C.ascentMeters.map { goal in
            badge(.totalAscent, goal, title: T.ascent(goal), done: totals.ascent, by: ascent.first { $0.total >= Double(goal) }?.activity)
        }
        badges += C.strengthCounts.map { goal in
            badge(.strengthCount, goal, title: T.strength(goal), done: strength.count, by: reached(strength, goal))
        }
        badges += C.weekCounts.map { goal in
            badge(.runWeeks, goal, title: T.weeks(goal), done: current, by: streaks.first { $0.length >= goal }?.activity)
        }
        badges = PlanBadges.keepingStored(badges, stored: stored, block: C.block)
        return HistoryBadgeBoard(
            board: PlanBadgeBoard(block: C.block, name: T.name, badges: badges, next: PlanBadges.next(badges)), totals: totals
        )
    }

    private static func badge(
        _ kind: PlanBadgeKind, _ goal: Int, parameter: String? = nil, title: String, done: Int, by activity: HistoryBadgeActivity?
    ) -> PlanBadge {
        let id = PlanBadges.id(kind, parameter ?? String(goal))
        return PlanBadge(
            id: id, kind: kind, title: title,
            earned: activity.map { PlanBadgeEarned(id: id, block: C.block, kind: kind, title: title, day: $0.day, activityId: $0.id) },
            progress: PlanBadgeProgress(done: min(done, goal), total: goal, nextDay: nil), isOpen: activity == nil
        )
    }

    private static func reaches(_ run: HistoryBadgeActivity, _ meters: Double) -> Bool {
        run.meters >= meters * PlanBadgesConstants.longReachShare
    }

    private static func reached(_ items: [HistoryBadgeActivity], _ goal: Int) -> HistoryBadgeActivity? {
        items.count >= goal ? items[goal - 1] : nil
    }

    private static func accumulated(
        _ runs: [HistoryBadgeActivity], value: (HistoryBadgeActivity) -> Double
    ) -> [(activity: HistoryBadgeActivity, total: Double)] {
        var total = 0.0
        return runs.map { run in
            total += value(run)
            return (run, total)
        }
    }

    private static func weekStreaks(_ runs: [HistoryBadgeActivity]) -> [(week: Day, length: Int, activity: HistoryBadgeActivity)] {
        var result: [(week: Day, length: Int, activity: HistoryBadgeActivity)] = []
        for run in runs {
            let week = run.day.isoWeekStart
            guard let last = result.last else {
                result.append((week, 1, run))
                continue
            }
            guard week > last.week else { continue }
            let follows = last.week.adding(days: PlanStreakConstants.daysPerWeek) == week
            result.append((week, follows ? last.length + 1 : 1, run))
        }
        return result
    }
}
