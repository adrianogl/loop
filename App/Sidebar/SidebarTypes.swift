import Foundation

struct SidebarShortcut: Identifiable, Equatable {
    let title: String
    let systemImage: String
    let url: String

    var id: String { url }
}

struct SidebarWeekSummary: Equatable {
    let doneMeters: Double
    let plannedMeters: Double
    let doneWorkouts: Int
    let plannedWorkouts: Int
    let next: String?

    var progress: Double { plannedMeters > 0 ? min(doneMeters / plannedMeters, 1) : 0 }
}
