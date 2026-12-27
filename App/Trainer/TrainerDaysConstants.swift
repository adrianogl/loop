import Insights
import SwiftUI

enum TrainerDaysConstants {
    static let minimumRunDays = 3
    static let cellSpacing = DSSpacing.s2
    static let cellScale = 0.75
    static let dayColumn: CGFloat = 40
    static let labelColumn: CGFloat = 64
    static let gridMinimumWidth: CGFloat = 660
    static let barHeight: CGFloat = 3
    static let cellHeight: CGFloat = 44
    static let fallbackTarget = TrainerTarget(kind: .text, name: "", text: "")
}
