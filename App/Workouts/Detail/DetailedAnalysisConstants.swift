import CoreGraphics
import Insights

enum GeneratedTextConstants {
    static let keyPrefix = "generatedText."
    static let entryPrefix = "generatedText.v2."
    static let pendingKey = "generatedText.v2.pending"
    static let version = "3"
}

enum DetailedScreenConstants {
    static let loadingTitle = "Montando a análise"
    static let loadingDetail = "Lendo os blocos, a FC e os treinos parecidos."
    static let buttonTitle = "Ver análise detalhada"
    static let screenTitle = "Análise detalhada"
    static let unavailable = "Este treino não tem o registro km a km para analisar."
    static let similarTitleFormat = "Contra %@ %@ anteriores"
    static let kmTitle = "Km a km"
    static let findingsTitle = "O que o histórico mostra"
    static let recommendationsTitle = "Para o próximo"
    static let coachTitle = "Texto do treinador"
    static let sourcesFormat = "Fontes: %@ e %@ de prontidão dos últimos %d dias."
    static let similarOne = "1 treino parecido"
    static let similarFormat = "%d treinos parecidos"
    static let readinessDayOne = "1 dia"
    static let readinessDaysFormat = "%d dias"
    static let barLabelWidth: CGFloat = 128
    static let barValueWidth: CGFloat = 62
    static let barHeight: CGFloat = 10
    static let metricValueSize: CGFloat = 30
    static let similarChartHeight: CGFloat = 96
    static let similarLineWidth: CGFloat = 1.5
    static let similarPointSize: CGFloat = 55
    static let similarCurrentSize: CGFloat = 130
    static let similarPadding = 0.12
    static let ruleDash: [CGFloat] = [4, 3]
    static let kilometerChartHeight: CGFloat = 92
    static let kilometerSpacing: CGFloat = 3
    static let kilometerRadius: CGFloat = 3
    static let kilometerMinimumShare = 0.16
    static let kilometerPaceRange = 20.0
    static let kilometerHeartRateRange = 15.0
    static let kilometerPickerWidth: CGFloat = 140
    static let kilometerAxisStepShort = 2
    static let kilometerAxisStepLong = 5
    static let kilometerAxisLongFrom = 13
    static let kilometerAxisMargin = 0.7
    static let climbsListed = 3
    static let contentMaxWidth: CGFloat = 640
}
