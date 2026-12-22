import Foundation

enum WorkoutsHubModel {
    static func screen(modeRaw: String, hasPlan: Bool, hasTrainerRoute: Bool) -> WorkoutsScreen {
        if hasTrainerRoute { return .week }
        switch WorkoutListMode(rawValue: modeRaw) {
        case .calendar: return .month
        case .week: return .week
        case nil: return hasPlan ? .week : .month
        }
    }

    static func mode(for screen: WorkoutsScreen) -> WorkoutListMode {
        switch screen {
        case .week: .week
        case .month: .calendar
        }
    }
}
