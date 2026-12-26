import CoreGraphics
import WorkoutAnalysis

enum SummaryTopicConstants {
    static let minimumTopics = 3
    static let maximumTopics = 5
    static let maximumAttention = 3
    static let listedPaces = 3
    static let finishRepeats = 3
    static let finishMinimumRepeats = 6
    static let finishMinimumGain = 2.0
    static let slowestMinimumGap = 2
    static let fadeMinimumKilometers = 2
    static let distanceStep = 100.0
    static let contextKinds: Set<FindingKind> = [.climbSlower, .descentFaster, .windAgainst, .courseDescentFaster]

    static let markWidth: CGFloat = 16
    static let goodMark = "✓"
    static let standoutMark = "↗\u{FE0E}"
    static let attentionMark = "!"
    static let goodSpoken = "Deu certo"
    static let standoutSpoken = "Se destacou"
    static let attentionSpoken = "Atenção"

    static let onTargetFormat = "%@ no alvo"
    static let offTargetFormat = "%@ fora do alvo"
    static let partialFormat = "%d dos %@ no alvo"
    static let averageFormat = "Média de %@/km."
    static let slowestFormat = " O %@ foi o mais lento, a %@."
    static let pacesFormat = "%@/km."
    static let slowerFormat = "%@ mais lento que o alvo, até %d s/km."
    static let slowerManyFormat = "%@ mais lentos que o alvo, até %d s/km."
    static let fasterFormat = "%@ mais rápido que o alvo, até %d s/km."
    static let fasterManyFormat = "%@ mais rápidos que o alvo, até %d s/km."
    static let countSubjectFormat = "%d tiros"
    static let countBlockSubjectFormat = "%d blocos"
    static let finishTitle = "Final forte"
    static let finishFormat = "Os três últimos saíram a %@."
    static let steadyTitle = "Ritmo no alvo"
    static let steadyFormat = "%@/km, com todos os km na faixa."
    static let mostlyTitleFormat = "%d de %d km no alvo"
    static let mostlyFormat = "Média de %@/km."
    static let fastStartTitle = "Começou rápido demais"
    static let fastStartFormat = "Km 1 a %@, %d s/km mais rápido que o alvo."
    static let fadeTitle = "O ritmo caiu no fim"
    static let fadeFormat = "Do km %d ao %d, %@/km, até %d s/km mais lento que o alvo."
    static let distanceTitle = "Distância completa"
    static let distanceHeatFormat = "%@, com %d °C."
    static let distanceFormat = "%@."
    static let signalTitles: [AboveExpectedKind: String] = [
        .heartRateAtPace: "FC mais baixa no mesmo ritmo",
        .recoveryDrop: "Recuperação mais rápida",
    ]
    static let signalFormats: [AboveExpectedKind: String] = [
        .heartRateAtPace: "%d bpm hoje, contra %d %@.",
        .recoveryDrop: "A FC caiu %d bpm na recuperação, contra %d %@.",
    ]
    static let signalPreviousFormat = "nos últimos %d"
    static let signalPreviousOne = "no último"
    static let readinessFormat = "Prontidão baixa, %@"
    static let warmupTitle = "Aquecimento no alvo"
    static let stridesTitle = "Strides feitos"
    static let stridesFormat = "%@, a %@/km de média."
    static let fastestTitleFormat = "%@ foi o mais rápido"
    static let paceTitleFormat = "Ritmo médio de %@/km"
    static let paceFormat = "%@ no total."
    static let heartRateTitleFormat = "FC média de %d bpm"
    static let heartRateText = "Na corrida inteira."
}
