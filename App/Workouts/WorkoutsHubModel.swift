import Foundation

enum WorkoutsHubModel {
    static func screen(modeRaw: String, hasPlan: Bool, hasTrainerRoute: Bool) -> WorkoutsScreen {
        if hasTrainerRoute { return .week }
        if WorkoutListMode(rawValue: modeRaw) == .calendar { return .month }
        return hasPlan ? .week : .done
    }

    static func toggledMode(from screen: WorkoutsScreen) -> WorkoutListMode {
        screen == .month ? .week : .calendar
    }
}
