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
    static let buttonBlocksDetail = "bloco a bloco, FC e comparação"
    static let buttonKilometersDetail = "km a km, FC e comparação"
    static let screenTitle = "Análise detalhada"
    static let unavailable = "Este treino não tem o registro km a km para analisar."
    static let openingPriority = 3.0
    static let trailingPriority = 2.0
    static let closingPriority = 1.0
    static let openingKinds: [NarrativeSectionKind] = [.summary, .workout, .heartRate, .worked]
    static let closingKinds: [NarrativeSectionKind] = [.context, .goal, .positive, .next]
    static let currentRowFormat = "Este, %@"
    static let comparedRowFormat = "%d de %@., %@"
    static let comparedRepeatsFormat = "%d × %@"
    static let otherFormat = "outro formato"
    static let comparedRunTitle = "treino"
    static let comparedPaceTitle = "pace"
    static let comparedHeartRateTitle = "FC"
    static let comparedRowPadding: CGFloat = 10
    static let kmTitle = "Km a km"
    static let sourcesFormat = "Fontes: %@ e %@ de prontidão dos últimos %d dias."
    static let similarOne = "1 treino parecido"
    static let similarFormat = "%d treinos parecidos"
    static let readinessDayOne = "1 dia"
    static let readinessDaysFormat = "%d dias"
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
}
