import CoreGraphics
import Foundation
import Insights

enum TrainerAdjustConstants {
    static let chips = TrainerAdjustChip.allCases
    static let categoryHints: [TrainerAdjustChip: TrainerRequestCategory] = [.pain: .pain, .lighterWeek: .fatigue, .goal: .goalChanged]
    static let excludedCategories: [TrainerAdjustChip: Set<TrainerRequestCategory>] = [.littleTime: [.moreTime]]
    static let dayWindow = 14
    static let weekendIndex = 5
    static let daysPerWeek = 7
    static let rowLimit = 8
    static let questionMark: Character = "?"
    static let dayColumnWidth: CGFloat = 52
    static let sendSize: CGFloat = 46
    static let fieldHeight: CGFloat = 46
    static let proposalBorderOpacity = 0.35
    static let sendSymbol = "arrow.up"
    static let buttonSymbol = "slider.horizontal.3"
    static let menuSymbol = "chevron.up.chevron.down"
}
