import CoreGraphics
import LoopCore

enum TrainerWeekSplitRule {
    private typealias C = TrainerWeekPaneConstants

    static func isSplit(width: CGFloat, isRegular: Bool, hasWeek: Bool) -> Bool {
        isRegular && hasWeek && width >= C.splitMinimumWidth
    }

    static func paneWidth(_ width: CGFloat) -> CGFloat {
        min(max(width - C.detailMinimumWidth, C.minimumWidth), C.maximumWidth)
    }

    static func twoColumnsWidth(inSplit: Bool) -> CGFloat {
        inSplit ? C.twoColumnsMinimumWidth : DSTwoColumnsConstants.minimumWidth
    }

    static func route(_ choice: TrainerPlanChoice?, today: Day) -> TrainerRoute? {
        choice?.day == today ? choice?.route : nil
    }

    static func opensInPlan(_ route: TrainerRoute?, runDay: Day?, week: Day?) -> Bool {
        guard let week else { return false }
        return switch route {
        case .day(let iso), .strengthDay(let iso, _): Day(iso: iso)?.weekStart == week
        case .workout: runDay?.weekStart == week
        default: false
        }
    }

    static func settled(_ route: TrainerRoute, entries: [TrainerWeekEntry]) -> TrainerRoute {
        guard case .strengthDay = route, let entry = entries.first(where: { TrainerWeekPaneText.matches($0, route) }) else { return route }
        return TrainerWeekPaneText.route(entry)
    }

    static func selection(_ chosen: TrainerRoute?, entries: [TrainerWeekEntry], today: Day, next: String?, closed: Day?) -> TrainerRoute? {
        if let chosen, isAvailable(chosen, entries: entries, closed: closed) { return settled(chosen, entries: entries) }
        let workouts = entries.filter { $0.workout != nil }
        let todays = entries.filter { $0.dayIso == today.iso }
        let entry = todays.first { $0.workout?.isRest == false || $0.strength?.activity != nil }
            ?? workouts.first { $0.workout?.rowId != nil && $0.workout?.rowId == next }
            ?? todays.first ?? workouts.last ?? entries.last
        return entry.map(TrainerWeekPaneText.route)
    }

    private static func isAvailable(_ route: TrainerRoute, entries: [TrainerWeekEntry], closed: Day?) -> Bool {
        if case .week(let iso) = route { return closed?.iso == iso }
        return entries.contains { TrainerWeekPaneText.matches($0, route) }
    }
}
