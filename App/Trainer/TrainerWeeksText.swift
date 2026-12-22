import Foundation
import Insights

enum TrainerWeeksText {
    private typealias C = TrainerWeeksConstants

    static func title(_ cell: TrainerWeekCell) -> String {
        guard !cell.isRace else { return C.racePrefix + cell.title }
        return C.indexPrefix + "\(cell.id)" + C.separator + TrainerPlanPageText.weekCellTitle(cell)
    }

    static func title(_ notice: TrainerNextWeekNotice) -> String {
        C.indexPrefix + "\(notice.index)" + C.separator + TrainerPlanPageText.weekRange(notice.start)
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
