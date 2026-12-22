import CoreGraphics
import Foundation

enum WorkoutCalendarConstants {
    static let modeKey = "workouts.listMode"
    static let monthNameFormat = "LLLL"
    static let dayTitleFormat = "EEEE, d 'de' MMMM"
    static let dayMonthFormat = "d 'de' MMMM"
    static let previousSymbol = "chevron.left"
    static let nextSymbol = "chevron.right"
    static let previousMonth = "Mês anterior"
    static let nextMonth = "Próximo mês"
    static let runSymbol = "figure.run"
    static let runLabel = "corrida"
    static let strengthLabel = "força"
    static let plannedRunLabel = "corrida planejada"
    static let plannedStrengthLabel = "força planejada"
    static let plannedMarkOpacity = 0.6
    static let kilometerUnit = "km"
    static let kilometerSuffix = " km"
    static let runsLabel = "corridas"
    static let timeLabel = "tempo"
    static let paceLabel = "pace médio"
    static let clear = "limpar"
    static let clearLabel = "Limpar seleção"
    static let emptyDay = "Nenhum treino neste dia."
    static let emptyPeriod = "Nenhum treino neste período."
    static let monthFormat = "%@."
    static let monthYearFormat = "%@ de %d."
    static let monthKilometersFormat = "%@ km."
    static let monthWithoutRuns = "Sem corrida."
    static let periodFormat = "%d a %@"
    static let weekTotalFormat = "Semana de %@, %@ km"
    static let extendAction = "Selecionar até este dia"
    static let selectWeekHint = "Seleciona a semana"
    static let separator = ", "
    static let noPace = "–"
    static let daysPerWeek = 7
    static let totalWidth: CGFloat = 46
    static let cellHeight: CGFloat = 46
    static let rowSpacing: CGFloat = 4
    static let markHeight: CGFloat = 12
    static let markSize: CGFloat = 10
    static let strengthMarkSize = CGSize(width: 15, height: 9)
    static let strengthMarkBar = CGRect(x: 5, y: 3.6, width: 5, height: 1.8)
    static let strengthMarkRadius: CGFloat = 1
    static let strengthMarkPlates = [
        CGRect(x: 0, y: 2, width: 2, height: 5),
        CGRect(x: 2.5, y: 0, width: 2.5, height: 9),
        CGRect(x: 10, y: 0, width: 2.5, height: 9),
        CGRect(x: 13, y: 2, width: 2, height: 5),
    ]
    static let markSpacing: CGFloat = 3
    static let dayMarkSpacing: CGFloat = 1
    static let totalSize: CGFloat = 17
    static let totalTopPadding: CGFloat = 8
    static let statSize: CGFloat = 24
    static let scale = 0.7
    static let selectionOpacity = 0.12
    static let pressDuration = 0.2
    static let navCircle: CGFloat = 34
    static let navButtonSize: CGFloat = 44
}
