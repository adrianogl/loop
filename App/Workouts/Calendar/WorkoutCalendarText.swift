import Foundation
import LoopCore

enum WorkoutCalendarText {
    private typealias C = WorkoutCalendarConstants

    static func value(_ info: WorkoutCalendarDay, isToday: Bool) -> String {
        if info.ran { return number(info.kilometers) }
        if info.plannedKilometers > 0 { return number(info.plannedKilometers) }
        return isToday ? C.today : C.blank
    }

    static func accessibility(_ day: Day, info: WorkoutCalendarDay) -> String {
        var parts = [WorkoutCalendarModel.dayTitle(day)]
        if info.ran { parts.append(number(info.kilometers) + C.kilometersRun) }
        if !info.ran && info.plannedKilometers > 0 { parts.append(number(info.plannedKilometers) + C.kilometersPlanned) }
        if info.strength || info.mfit { parts.append(C.legendStrength) }
        return parts.joined(separator: C.separator)
    }

    private static func number(_ kilometers: Double) -> String {
        let rounded = (kilometers * 10).rounded() / 10
        return rounded == rounded.rounded() ? "\(Int(rounded))" : TodayText.decimal(rounded, fractionDigits: 1)
    }
}
