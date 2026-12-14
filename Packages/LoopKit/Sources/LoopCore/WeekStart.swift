import Foundation
import Synchronization

public enum WeekStart: String, Codable, Sendable, CaseIterable {
    case monday, sunday

    private static let shared = Mutex<WeekStart>(.monday)

    @TaskLocal public static var scoped: WeekStart?

    public static var current: WeekStart {
        get { scoped ?? shared.withLock { $0 } }
        set { shared.withLock { $0 = newValue } }
    }

    public static func stored(_ raw: String?) -> WeekStart {
        raw.flatMap(WeekStart.init(rawValue:)) ?? .monday
    }

    public var isoWeekday: Int {
        switch self {
        case .monday: WeekStartConstants.mondayISOWeekday
        case .sunday: WeekStartConstants.sundayISOWeekday
        }
    }

    public var calendarFirstWeekday: Int {
        switch self {
        case .monday: WeekStartConstants.mondayCalendarWeekday
        case .sunday: WeekStartConstants.sundayCalendarWeekday
        }
    }

    public var isoWeekdays: [Int] {
        (0..<WeekStartConstants.daysPerWeek).map { (isoWeekday - 1 + $0) % WeekStartConstants.daysPerWeek + 1 }
    }

    public var lastISOWeekday: Int {
        isoWeekdays[WeekStartConstants.daysPerWeek - 1]
    }

    public func ordered<T>(_ mondayFirst: [T]) -> [T] {
        guard mondayFirst.count == WeekStartConstants.daysPerWeek else { return mondayFirst }
        return isoWeekdays.map { mondayFirst[$0 - 1] }
    }

    public func position(ofISOWeekday weekday: Int) -> Int {
        (weekday - isoWeekday + WeekStartConstants.daysPerWeek) % WeekStartConstants.daysPerWeek
    }

    public func sorted(_ weekdays: some Sequence<Int>) -> [Int] {
        weekdays.sorted { position(ofISOWeekday: $0) < position(ofISOWeekday: $1) }
    }

    public var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = calendarFirstWeekday
        return calendar
    }
}
