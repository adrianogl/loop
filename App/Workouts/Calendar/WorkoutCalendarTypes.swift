import Foundation

enum WorkoutListMode: String {
    case week, calendar, done
}

struct WorkoutCalendarDay: Equatable {
    var ran = false
    var plannedRun = false
    var strength = false
    var mfit = false
    var kilometers: Double = 0
    var plannedKilometers: Double = 0
}

struct WorkoutCalendarSummary: Equatable {
    let runs: Int
    let kilometers: Double
    let strength: Int
}
