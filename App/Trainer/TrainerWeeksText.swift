import Foundation
import Insights

enum TrainerWeeksText {
    private typealias C = TrainerWeeksConstants

    static func title(_ cell: TrainerWeekCell) -> String {
        guard !cell.isRace else { return C.racePrefix + cell.title }
        guard let number = cell.number else { return TrainerPlanPageText.weekCellTitle(cell) }
        return C.indexPrefix + "\(number)" + C.separator + TrainerPlanPageText.weekCellTitle(cell)
    }

    static func detail(_ cell: TrainerWeekCell, board: TrainerScoreboard?) -> String? {
        if let board, cell.isPast, let line = TrainerUpNextText.scoreboardLine(board) { return line }
        if cell.isLight { return TrainerText.lightCell }
        return cell.detail.hasPrefix(TrainerText.recoveryWeek) ? cell.detail : nil
    }

    static func status(_ cell: TrainerWeekCell, board: TrainerScoreboard?) -> TrainerBoardStatus? {
        if cell.isCurrent { return TrainerBoardStatus(text: C.now, tone: .good, isSymbol: false) }
        guard let closed = board?.longClosed else { return nil }
        return closed
            ? TrainerBoardStatus(text: C.longClosed, tone: .done, isSymbol: false)
            : TrainerBoardStatus(text: C.longOpen, tone: .attention, isSymbol: false)
    }
}
