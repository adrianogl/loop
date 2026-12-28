import Foundation
import Insights
import LoopCore

struct SidebarWeekSummary: Equatable {
    let doneMeters: Double
    let plannedMeters: Double
    let doneWorkouts: Int
    let plannedWorkouts: Int
    let bars: [DSWeekBar]
    let next: String?
}
