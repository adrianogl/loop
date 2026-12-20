import CoreGraphics

enum ReadinessHistoryConstants {
    static let title = "Últimos 30 dias"
    static let dayAxis = "Dia"
    static let scoreAxis = "Prontidão"
    static let averageSeries = "Média de 7 dias"
    static let caption = "Barras: quanto mais contraste com o fundo, mais forte. A de hoje em destaque. Linha: média de 7 dias."
    static let averageDays = 7
    static let minimumScores = 2
    static let labelCount = 4
    static let height: CGFloat = 130
    static let barWidthRatio: CGFloat = 0.66
    static let barCorner: CGFloat = 2
    static let averageOpacity = 0.85
    static let averageLineWidth: CGFloat = 1.6
    static let thresholdDash: [CGFloat] = [3, 3]
}
