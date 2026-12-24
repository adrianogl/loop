import CoreGraphics
import Foundation
import Insights

enum TrainerReorderConstants {
    static let workoutPrefix = "w"
    static let originalPrefix = "o"
    static let strengthPrefix = "s"
    static let payloadSeparator: Character = ":"
    static let dayColumnWidth: CGFloat = 44
    static let trayDash: [CGFloat] = [6, 4]
    static let trayLineWidth: CGFloat = 1.5
    static let dropHighlightWidth: CGFloat = 1.5
    static let pastOpacity = 0.5
    static let gripSymbol = "line.3.horizontal"
    static let changedTag = "mudou"
    static let tagSeparator = " · "
    static let doneMark = "✓"
    static let rowMinHeight: CGFloat = 44
    static let countSize: CGFloat = 64
    static let restoreSymbol = "arrow.counterclockwise"
    static let traySymbol = "tray"
    static let arrow = "→"
    static let hardKinds: Set<TrainerDayKind> = [.threshold, .vo2max, .long, .race]
}
