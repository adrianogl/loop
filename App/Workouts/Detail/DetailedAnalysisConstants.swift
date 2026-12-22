import CoreGraphics
import Insights

enum GeneratedTextConstants {
    static let keyPrefix = "generatedText."
    static let entryPrefix = "generatedText.v2."
    static let pendingKey = "generatedText.v2.pending"
    static let version = "3"
}

enum DetailedScreenConstants {
    static let coachTimeoutSeconds = 8.0
    static let coachKey = "detailed.workout.v2"
    static let generatingLabel = "Gerando no aparelho"
    static let skeletonWidths: [CGFloat] = [1, 0.94, 0.97, 0.58]
    static let skeletonLineHeight: CGFloat = 12
    static let skeletonLineSpacing: CGFloat = 8
    static let writingTitle = "Escrevendo a análise"
    static let writingDetail = "O Apple Intelligence está lendo os blocos, a FC e os treinos parecidos."
    static let buttonTitle = "Ver análise detalhada"
    static let screenTitle = "Análise detalhada"
    static let unavailable = "Este treino não tem o registro km a km para analisar."
    static let similarTitleFormat = "Contra %@ %@ anteriores"
    static let kmTitle = "Km a km"
    static let findingsTitle = "O que o histórico mostra"
    static let recommendationsTitle = "Para o próximo"
    static let coachTitle = "Texto do treinador"
    static let sourcesFormat = "Fontes: %d treinos parecidos e %d dias de prontidão dos últimos %d dias."
    static let barLabelWidth: CGFloat = 104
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
    static let blocksListed = 4
    static let climbsListed = 3
    static let breaksListed = 3
    static let contentMaxWidth: CGFloat = 640
}
