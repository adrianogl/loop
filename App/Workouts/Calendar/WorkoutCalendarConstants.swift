import CoreGraphics
import Foundation

enum WorkoutCalendarConstants {
    static let modeKey = "workouts.listMode"
    static let monthFormat = "LLLL 'de' yyyy"
    static let monthNameFormat = "LLLL"
    static let dayTitleFormat = "EEEE, d 'de' MMMM"
    static let previousSymbol = "chevron.left"
    static let nextSymbol = "chevron.right"
    static let previousMonth = "Mês anterior"
    static let nextMonth = "Próximo mês"
    static let legendStrength = "força"
    static let monthLabel = "Mês"
    static let runLabel = "Corrida"
    static let strengthLabel = "Força"
    static let emptyDay = "Nenhum treino neste dia."
    static let dotSpacing: CGFloat = 3
    static let cellSpacing: CGFloat = 4
    static let cellRadius: CGFloat = 12
    static let cellVerticalPadding: CGFloat = 6
    static let outsideOpacity = 0.35
    static let kilometersSize: CGFloat = 15
    static let scale = 0.7
    static let markSpacing: CGFloat = 2
    static let valueHeight: CGFloat = 18
    static let cellHeight: CGFloat = 44
    static let selectedBorder: CGFloat = 1.5
    static let navCircle: CGFloat = 30
    static let strengthMark = "▪"
    static let today = "hoje"
    static let blank = " "
    static let separator = ", "
    static let kilometersRun = " km corridos"
    static let kilometersPlanned = " km planejados"
    static let legend = "número = km corrido · cinza = planejado · ▪ força"
    static let navButtonSize: CGFloat = 44
}
