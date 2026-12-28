import Foundation
import Insights
import LoopCore

enum WeekClosingRule {
    private typealias C = WeekClosingConstants

    static func recomputes(isLast: Bool, isInPlan: Bool, copy: WeekClosing?, planStamp: Int?, persists: Bool) -> Bool {
        guard let copy else { return isInPlan }
        guard isInPlan, persists, isSamePlan(copy, planStamp: planStamp) else { return false }
        return isLast || !isSettled(copy)
    }

    static func planStamp(_ plan: TrainerPlan?) -> Int? {
        plan?.versions.first.map { Int($0.createdAt.timeIntervalSince1970) }
    }

    static func isSamePlan(_ copy: WeekClosing?, planStamp: Int?) -> Bool {
        guard let copy else { return true }
        if let closed = copy.planStamp { return closed == planStamp }
        return planStamp.map { TimeInterval($0) <= copy.updatedAt.timeIntervalSince1970 } ?? true
    }

    static func isRecent(_ date: Date?, now: Date = .now) -> Bool {
        date.map { now.timeIntervalSince($0) <= C.recentSync } ?? false
    }

    static func isSettled(_ closing: WeekClosing) -> Bool {
        guard let start = Day(iso: closing.start) else { return true }
        return Day.today(now: closing.updatedAt) >= start.adding(days: WeeklyPublishConstants.daysPerWeek)
    }

    static func moment(now: Date, next: Day) -> Date {
        Day.today(now: now) > next ? next.chartDate.addingTimeInterval(C.middaySeconds) : now
    }

    static func isWide(_ size: CGSize) -> Bool {
        size.width - BrandConstants.screenPadding * 2 >= C.wideMinimumWidth
    }

    static func isSideBySide(_ size: CGSize) -> Bool {
        isWide(size) && size.width > size.height
    }
}
