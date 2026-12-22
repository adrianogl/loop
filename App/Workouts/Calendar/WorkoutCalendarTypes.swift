import Foundation

enum WorkoutListMode: String {
    case week, calendar
}

struct WorkoutCalendarDay: Equatable {
    var ran = false
    var strength = false
    var kilometers: Double = 0
    var plannedRun = false
    var plannedStrength = false
}

struct WorkoutPeriodSummary: Equatable {
    var runs = 0
    var strength = 0
    var kilometers: Double = 0
    var seconds: Double = 0
    var paceSeconds: Double?
}

struct WorkoutPeriodStat: Equatable, Identifiable {
    let value: String
    let label: String

    var id: String { label }
}
