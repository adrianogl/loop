import CoreGraphics

enum TrainerStageConstants {
    static let barWidth: CGFloat = 10
    static let barHeight: CGFloat = 34
    static let barRadius: CGFloat = 3
    static let restBarHeight: CGFloat = 16
    static let rowPadding: CGFloat = 10
    static let valueSize: CGFloat = 20
    static let chartHeight: CGFloat = 72
    static let wideChartHeight: CGFloat = 130

    static let times = "×"
    static let each = " cada"
    static let oneKilometer = "1 km"
    static let paceUnit = "/km"
    static let clockMark = ":"
    static let partSeparator = " · "
    static let listSeparator = ", "
    static let heartRatePrefix = "FC "
    static let restBetweenFormat = "%@ parado entre eles"
    static let movingBetweenFormat = "%@ andando ou trotando leve entre eles"
    static let jogBetweenFormat = "%@ de trote entre eles"
    static let hillJogFormat = "desça os %@ trotando leve ou andando"
    static let hillWalkFormat = "%@ de volta caminhando até recuperar"
    static let hillZone = 5
    static let hillName = "Subida"
    static let longPauseFormat = "%@ parado entre eles, água e gel"
    static let atPaceFormat = " a %@"
    static let seriesNames = [
        "Limiar": " no limiar", "Subida": " em subida", "VO2 máx": " em VO2", "Pace-alvo": " no pace-alvo", "Repetição R": " em pace R", "Ritmo de prova": " no ritmo de prova", "Longão": " em ritmo de longão", "Bloco": "",
    ]
}
