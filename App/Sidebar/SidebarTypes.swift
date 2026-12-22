import Foundation

struct SidebarWeekSummary: Equatable {
    let doneMeters: Double
    let plannedMeters: Double
    let doneWorkouts: Int
    let plannedWorkouts: Int
    let next: String?

    var progress: Double { plannedMeters > 0 ? min(doneMeters / plannedMeters, 1) : 0 }
}
