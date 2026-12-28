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
        case .day(let iso): Day(iso: iso)?.weekStart == week
        case .workout: runDay?.weekStart == week
        default: false
        }
    }

    static func selection(_ chosen: TrainerRoute?, items: [TrainerWeekItem], today: Day, next: String?, closed: Day?) -> TrainerRoute? {
        if let chosen, isAvailable(chosen, items: items, closed: closed) { return chosen }
        let todays = items.filter { $0.day == today }
        let item = todays.first { !$0.isRest } ?? items.first { $0.rowId != nil && $0.rowId == next } ?? todays.first ?? items.last
        return item.map(TrainerWeekPaneText.route)
    }

    private static func isAvailable(_ route: TrainerRoute, items: [TrainerWeekItem], closed: Day?) -> Bool {
        switch route {
        case .day(let iso): items.contains { $0.rowId == iso }
        case .workout(let id): items.contains { $0.activityIds.contains(id) }
        case .week(let iso): closed?.iso == iso
        default: false
        }
    }
}
