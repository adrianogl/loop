import SwiftUI

struct TrainerWeekPaneRow: Identifiable {
    let id: String
    let route: TrainerRoute
    let lane: TrainerWeekLaneData
    let isSelected: Bool
}
