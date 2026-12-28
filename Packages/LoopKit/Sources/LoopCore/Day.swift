import Foundation
import Synchronization

private typealias C = DayConstants

public struct Day: Hashable, Comparable, Codable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        let monthIndex = month - 1
        let normalizedYear = year + Day.floorDivide(monthIndex, C.monthsPerYear)
        let normalizedMonth = monthIndex - Day.floorDivide(monthIndex, C.monthsPerYear) * C.monthsPerYear + 1
        self.init(dayNumber: Day.dayNumber(year: normalizedYear, month: normalizedMonth, day: 1) + day - 1)
    }

    private init(dayNumber: Int) {
        let shifted = dayNumber + C.epochShift
        let era = Day.floorDivide(shifted, C.daysPerEra)
        let dayOfEra = shifted - era * C.daysPerEra
        let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let marchMonth = (5 * dayOfYear + 2) / 153
        let month = marchMonth < 10 ? marchMonth + C.marchBasedMonthOffset : marchMonth - 9
        self.year = yearOfEra + era * C.yearsPerEra + (month <= 2 ? 1 : 0)
        self.month = month
        self.day = dayOfYear - (153 * marchMonth + 2) / 5 + 1
    }

    public init?(iso: String) {
        let parts = iso.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), (1...31).contains(day)
        else { return nil }
        let candidate = Day(year: year, month: month, day: day)
        guard candidate.year == year, candidate.month == month, candidate.day == day else { return nil }
        self = candidate
    }

    public init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        guard let parsed = Day(iso: value) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Data inválida: \(value)")
            )
        }
        self = parsed
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(iso)
    }

    public var iso: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public func adding(days: Int) -> Day {
        Day(dayNumber: dayNumber + days)
    }

    public func days(until other: Day) -> Int {
        other.dayNumber - dayNumber
    }

    public static func today(in timeZone: TimeZone = .current, now: Date = .now) -> Day {
        let components = calendar(in: timeZone).dateComponents([.year, .month, .day], from: now)
        return Day(year: components.year!, month: components.month!, day: components.day!)
    }

    private static let calendars = Mutex<[TimeZone: Calendar]>([:])

    private static func calendar(in timeZone: TimeZone) -> Calendar {
        calendars.withLock { cache in
            if let cached = cache[timeZone] { return cached }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            cache[timeZone] = calendar
            return calendar
        }
    }

    public var weekStart: Day {
        weekStart(startingOn: .current)
    }

    public func weekStart(startingOn start: WeekStart) -> Day {
        adding(days: -start.position(ofISOWeekday: isoWeekday))
    }

    public func calendarWeeks(until other: Day, startingOn start: WeekStart = .current) -> Int {
        weekStart(startingOn: start).days(until: other.weekStart(startingOn: start)) / C.daysPerWeek + 1
    }

    public var isoWeekStart: Day {
        weekStart(startingOn: .monday)
    }

    public var mainISOWeekStart: Day {
        adding(days: 3).isoWeekStart
    }

    public func firstDay(onISOWeekday weekday: Int) -> Day {
        adding(days: (weekday - isoWeekday + 7) % 7)
    }

    public var isoWeekday: Int {
        let offset = dayNumber + C.isoWeekdayOfEpoch - 1
        return offset - Day.floorDivide(offset, C.daysPerWeek) * C.daysPerWeek + 1
    }

    public static func < (lhs: Day, rhs: Day) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    private var dayNumber: Int {
        Day.dayNumber(year: year, month: month, day: day)
    }

    private static func dayNumber(year: Int, month: Int, day: Int) -> Int {
        let marchYear = month <= 2 ? year - 1 : year
        let era = floorDivide(marchYear, C.yearsPerEra)
        let yearOfEra = marchYear - era * C.yearsPerEra
        let marchMonth = month > 2 ? month - C.marchBasedMonthOffset : month + 9
        let dayOfYear = (153 * marchMonth + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * C.daysPerEra + dayOfEra - C.epochShift
    }

    private static func floorDivide(_ value: Int, _ divisor: Int) -> Int {
        value >= 0 ? value / divisor : -((-value + divisor - 1) / divisor)
    }
}
