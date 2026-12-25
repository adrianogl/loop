import Foundation

extension Day {
    public var dayMonth: String { String(format: DayTextConstants.dayMonthFormat, day, month) }
    public var paddedDay: String { String(format: DayTextConstants.dayFormat, day) }
}
