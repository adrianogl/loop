import Foundation
import Insights
import LoopCore

enum TrainerStartDates {
    static func nextMonday(from today: Day) -> Day {
        today.isoWeekStart == today ? today : today.isoWeekStart.adding(days: TrainerConstants.weekdayCount)
    }

    static func pending(_ plan: TrainerPlan?, today: Day) -> Day? {
        plan?.startsOn.flatMap { $0 > today ? $0 : nil }
    }

    static func precedes(_ target: Day?, start: Day?) -> Bool {
        guard let target, let start else { return false }
        return target <= start
    }

    static func date(_ day: Day) -> Date {
        Calendar.current.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .now
    }

    static func bounds(from first: Day, before target: Day? = nil) -> ClosedRange<Date> {
        let limit = first.adding(days: TrainerCyclePlanConstants.datePickerWeeks * TrainerConstants.weekdayCount)
        return date(first)...date(max(first, min(limit, target?.adding(days: -1) ?? limit)))
    }
}
