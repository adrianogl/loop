import SwiftUI

struct TrainerWeekPaneRow: Identifiable {
    let id: String
    let route: TrainerRoute
    let day: String
    let title: Text
    let distance: String?
    let score: Int?
    let status: TrainerBoardStatus?
    let isSelected: Bool
}
