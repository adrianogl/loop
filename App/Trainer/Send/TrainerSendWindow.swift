import Foundation
import TrainingCore

enum TrainerSendWindow {
    private typealias C = TrainerSendConstants

    static func weekStart(today: Day, published: Day?) -> Day {
        guard let published, published > today.weekStart else { return today.weekStart }
        return published
    }

    static func lastDay(today: Day, published: Day?) -> Day {
        weekStart(today: today, published: published).adding(days: C.weekLastOffset)
    }

    static func mfitLast(programEnd: Day, windowLast: Day) -> Day {
        min(programEnd, windowLast)
    }

    static func staleLast(windowLast: Day, recordDays: [Day]) -> Day {
        ([windowLast] + recordDays).max() ?? windowLast
    }

    static func shownLast(weekStart: Day, days: [Day]) -> Day {
        let sunday = weekStart.adding(days: C.weekLastOffset)
        return days.contains(sunday) ? sunday : weekStart.adding(days: C.saturdayOffset)
    }

    static func outside(
        _ records: [String: TrainerSentRecord], before first: Day, last: Day, protectedAfter: Day?
    ) -> [(key: String, record: TrainerSentRecord)] {
        records
            .filter { _, record in
                guard let day = Day(iso: record.day) else { return false }
                return day < first || (day > last && deletable(day, protectedAfter: protectedAfter))
            }
            .map { (key: $0.key, record: $0.value) }
            .sorted { ($0.record.day, $0.key) < ($1.record.day, $1.key) }
    }

    static func keptFrom(today: Day, weekStart: Day) -> Day {
        min(today, weekStart)
    }

    static func deletable(_ day: Day, protectedAfter: Day?) -> Bool {
        protectedAfter.map { day <= $0 } ?? true
    }

    static func union(
        _ first: [(key: String, record: TrainerSentRecord)], _ second: [(key: String, record: TrainerSentRecord)]
    ) -> [(key: String, record: TrainerSentRecord)] {
        let keys = Set(first.map(\.key))
        return (first + second.filter { !keys.contains($0.key) }).sorted { ($0.record.day, $0.key) < ($1.record.day, $1.key) }
    }
}
