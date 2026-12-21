import Foundation
import LoopCore

enum TrainerStrengthPageText {
    private typealias C = TrainerStrengthPageConstants

    static let sourcesTitle = "De onde vem"

    static func weekTitle(_ rows: [TrainerStrengthWeekRow]) -> String {
        guard !rows.isEmpty else { return TrainerStrengthText.weekSection }
        return TrainerStrengthText.weekSection + String(format: C.doneFormat, rows.filter(\.isDone).count, rows.count)
    }

    static func status(_ row: TrainerStrengthWeekRow) -> String? {
        if row.isDone { return C.done }
        return row.isToday ? C.today : nil
    }

    static func headline(_ rows: [TrainerStrengthWeekRow], today: Day) -> (String, String?) {
        let todayRows = rows.filter(\.isToday)
        if let first = todayRows.first {
            return (String(format: C.todayFormat, first.title), first.isDone ? C.doneToday : nil)
        }
        guard let next = rows.first(where: { !$0.isToday && $0.id > today.iso }) else { return (C.none, nil) }
        return (C.none, String(format: C.nextFormat, next.weekday, next.title, next.origin))
    }
}
