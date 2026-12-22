import SwiftUI

enum SessionEffortConstants {
    static let title = "Esforço"
    static let chartTitle = "Ao longo do treino"
    static let paceOption = "Ritmo"
    static let heartRateOption = "FC"
    static let maximumHeartRate = "FC máx"
    static let groupPaceHeader = "ritmo"
    static let zonesDisclosure = "Ver zonas em detalhe"
    static let missing = "—"

    static let firstHalf = "1ª metade"
    static let secondHalf = "2ª metade"
    static let blockFormat = "%dº bloco"
    static let repeatFormat = "%dº tiro"
    static let slowerFormat = "%d s mais lento"
    static let fasterFormat = "%d s mais rápido"
    static let equal = "igual"
    static let moreBeatsFormat = "%d bpm a mais"
    static let fewerBeatsFormat = "%d bpm a menos"

    static let slightly = "um pouco "
    static let slowerWord = "mais lento"
    static let fasterWord = "mais rápido"
    static let heartRateHigherFormat = "a FC %d bpm mais alta"
    static let heartRateLowerFormat = "a FC %d bpm mais baixa"
    static let heartRateStable = "a FC estável"
    static let halvesMoreEffortFormat = "No fim, mais esforço para um ritmo %@."
    static let halvesMoreEffortSamePace = "No fim, mais esforço para um ritmo parecido."
    static let halvesStable = "Ritmo e FC estáveis do começo ao fim."
    static let halvesPaceStable = "Ritmo estável do começo ao fim."
    static let halvesSamePaceFormat = "Ritmo parecido no fim, com %@."
    static let halvesChangedFormat = "Ritmo %@ no fim, com %@."
    static let halvesPaceChangedFormat = "Ritmo %@ no fim."
    static let blocksMoreEffortFormat = "No último bloco, mais esforço para um ritmo %@."
    static let blocksStable = "Ritmo e FC estáveis do primeiro ao último bloco."
    static let blocksStableEnds = "Ritmo e FC parecidos no primeiro e no último bloco."
    static let blocksPaceStable = "Ritmo estável do primeiro ao último bloco."
    static let blocksPaceStableEnds = "Ritmo parecido no primeiro e no último bloco."
    static let blocksEqualPaceFormat = "Ritmo igual do primeiro ao último, com %@."
    static let blocksSamePaceFormat = "Ritmo parecido do primeiro ao último, com %@."
    static let blocksSamePaceEndsFormat = "Ritmo parecido no primeiro e no último bloco, com %@."
    static let blocksChangedFormat = "Ritmo %@ no último bloco, com %@."
    static let blocksPaceChangedFormat = "Ritmo %@ no último bloco."
    static let repeatsSteady = "Ritmo firme até o último tiro."
    static let repeatsSteadyEnds = "Primeiro e último tiro no mesmo ritmo."
    static let repeatsChangedFormat = "Último tiro %@ que o primeiro."
    static let oneCompleteFormat = "Só um %@ completo, sem comparação."
    static let noneCompleteFormat = "Nenhum %@ completo, sem comparação."
    static let blockNoun = "bloco"
    static let repeatNoun = "tiro"

    static let allOnTargetFormat = "Os %@ trechos%@ saíram no alvo."
    static let oneOnTarget = "O único trecho completo saiu no alvo."
    static let oneOffTarget = "O único trecho completo saiu fora do alvo."
    static let someOnTargetFormat = "%d de %d trechos%@ %@ no alvo."
    static let noneOnTargetFormat = "Nenhum dos %@ trechos%@ saiu no alvo."
    static let completeSuffix = " completos"
    static let leftOne = "saiu"
    static let leftMany = "saíram"
    static let numberWords = [2: "dois", 3: "três", 4: "quatro", 5: "cinco", 6: "seis", 7: "sete", 8: "oito", 9: "nove", 10: "dez"]

    static let groupRepeatFormat = "%d × %@"
    static let groupPartialFormat = "%d de %d × %@"
    static let easyPlural = "leves"
    static let hardPlural = "fortes"
    static let easySingular = "leve"
    static let hardSingular = "forte"
    static let singleKilometer = "1 km"
    static let easyZone = 2
    static let targetFormat = "alvo %@"
    static let zoneFormat = "Z%d"
    static let rangeFormat = "%@–%@"
    static let beatsFormat = "%@ bpm"
    static let percentFormat = "%@%% da FC máx"
    static let openLowFormat = "a partir de %@"
    static let onTarget = "no alvo"
    static let partOnTargetFormat = "%d de %d no alvo"
    static let heartRateAbove = "FC acima"
    static let heartRateBelow = "FC abaixo"
    static let noTarget = "sem alvo"

    static let start = "início"
    static let bandFormat = "faixa: alvo %@"
    static let eachBlock = "de cada bloco"
    static let eachPart = "de cada trecho"
    static let noHeartRateTarget = "sem alvo de FC"
    static let paceAccessibilityFormat = "Gráfico de ritmo ao longo do treino, de %@ a %@ por km"
    static let heartRateAccessibilityFormat = "Gráfico de frequência cardíaca ao longo do treino, de %d a %d bpm"

    static let timeTitle = "Tempo na FC alvo"
    static let blocksTimeTitle = "Tempo dos blocos na FC alvo"
    static let partsTimeTitle = "Tempo na FC alvo de cada trecho"
    static let belowFormat = "%@ abaixo"
    static let insideFormat = "%@ no alvo"
    static let aboveFormat = "%@ acima"
    static let minutesFormat = "%d min"
    static let underOneMinute = "< 1 min"
    static let secondsPerMinute = 60.0

    static let watchBelowFormat = "As zonas do seu relógio estão %d bpm abaixo das calculadas pelo limiar."
    static let watchAboveFormat = "As zonas do seu relógio estão %d bpm acima das calculadas pelo limiar."
    static let watchEffectFormat = " Por elas, este treino teria %d%% em Z%d."

    static let kilometerMarkFormat = "Km %d"
    static let markSeparator = " · "
    static let markHighlightOpacity = 0.1
    static let markMinimumScale = 0.7

    static let chartHeight: CGFloat = 150
    static let stackedTypeSize = DynamicTypeSize.xxLarge
    static let toggleWidth: CGFloat = 164
    static let barHeight: CGFloat = 26
    static let bandOpacity = 0.24
    static let bandCornerRadius: CGFloat = 4
    static let lineWidth: CGFloat = 2.2
    static let targetColorZone = 2
    static let aboveColorZone = 3
    static let numberSize: CGFloat = 22
    static let groupNumberSize: CGFloat = 18
    static let axisMarks = 3
    static let domainPadding = 0.15
    static let minimumPaceSpan = 20.0
    static let minimumHeartRateSpan = 20.0
    static let rampShare = 0.05
}
