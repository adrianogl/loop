import SwiftUI

enum WorkoutBarConstants {
    static let roundingSeconds = 1
    static let barsPerBlock = 1_000
    static let fullKilometerShare = 0.9
    static let shortestMeters = 100.0
    static let shortestWeight = 0.8
    static let largestWeight = 4.5
    static let pauseWeight = 0.5
    static let pauseShare = 0.07
    static let scalePaddingRatio = 0.6
    static let minimumPacePadding = 35.0
    static let minimumHeartRatePadding = 20.0
    static let topPaddingRatio = 0.06

    static let onTargetOpacity = 0.62
    static let pauseOpacity = 0.22
    static let unselectedOpacity = 0.35
    static let borderWidth: CGFloat = 1.5
    static let borderDash: [CGFloat] = [4, 3]
    static let barRadius: CGFloat = 4
    static let barSpacing: CGFloat = 2
    static let denseSpacing: CGFloat = 1
    static let denseBars = 45
    static let groupSpacing: CGFloat = 12
    static let minimumGroupWidth: CGFloat = 38
    static let compactHeight: CGFloat = 130
    static let regularHeight: CGFloat = 150
    static let averageSize: CGFloat = 16
    static let minimumTextScale = 0.6
    static let largestChartText = DynamicTypeSize.xLarge
    static let toggleWidth: CGFloat = 170
    static let legendSwatch: CGFloat = 9
    static let legendRadius: CGFloat = 2.5

    static let tileColumns = 6
    static let largeTextTileColumns = 3
    static let tileSpacing: CGFloat = 6
    static let tileValueSize: CGFloat = 17
    static let sectionValueSize: CGFloat = 20

    static let paceTitle = "Ritmo no treino"
    static let heartRateTitle = "FC no treino"
    static let paceSubtitle = "barra mais alta é mais rápida"
    static let heartRateSubtitle = "barra mais alta é FC mais alta"
    static let paceOption = "Ritmo"
    static let heartRateOption = "FC"
    static let barHint = "Toque numa barra para ver o ritmo, o alvo e a FC."
    static let barHintWithoutTarget = "Toque numa barra para ver o ritmo e a FC."
    static let kilometerHint = "Toque num km para ver o ritmo e o alvo."
    static let kilometerHintWithoutTarget = "Toque num km para ver o ritmo e a FC."

    static let legendOnTarget = "no alvo"
    static let legendFaster = "mais rápido"
    static let legendSlower = "mais lento"
    static let legendHeartRateAbove = "FC acima do alvo"
    static let legendHeartRateBelow = "FC abaixo do alvo"
    static let legendPause = "pausa ou trote"

    static let onTargetFormat = "no alvo de %@"
    static let onTargetFasterFormat = "no alvo de %@ (%d s mais rápido)"
    static let onTargetSlowerFormat = "no alvo de %@ (%d s mais lento)"
    static let fasterFormat = "%d s mais rápido que o alvo de %@"
    static let slowerFormat = "%d s mais lento que o alvo de %@"
    static let heartRateAboveFormat = "FC acima do alvo de %@"
    static let heartRateBelowFormat = "FC abaixo do alvo de %@"
    static let targetFormat = "alvo de %@"
    static let heartRateFormat = "FC %d"
    static let notDone = "não feito"
    static let incomplete = "incompleto"
    static let separator = ", "
    static let nameSeparator = ": "

    static let pause = "Pausa"
    static let jog = "Trote"
    static let warmup = "Aquecimento"
    static let warmupShort = "Aquece"
    static let cooldown = "Desaquecimento"
    static let cooldownShort = "Desaquece"
    static let strides = "Strides"
    static let stridesFormat = "Strides %@"
    static let run = "Corrida"
    static let block = "Bloco"
    static let kilometerFormat = "Km %d"
    static let kilometerShortFormat = "km %d"
    static let partKilometerFormat = "%@, km %d"
    static let ordinalFormat = "%dº"
    static let repeatFormat = "%dº tiro"
    static let repeatSizedFormat = "%dº tiro de %@"
    static let blockFormat = "%dº bloco"
    static let blockSizedFormat = "%dº bloco de %@"
    static let strideFormat = "%dº stride"
    static let seriesFormat = "%d × %@"
    static let titleFormat = "%@, %@"
    static let meterUnit = " m"

    static let targetDetailFormat = "alvo %@"
    static let pauseDetailFormat = "pausa %@"
    static let jogDetailFormat = "trote %@"
    static let detailSeparator = " · "
    static let average = "média"
    static let sectionHint = "Toque num bloco para ver a FC e a pausa de cada trecho."
    static let kilometerSectionHint = "Toque para ver a FC e o desnível de cada km."
    static let kilometerSectionHintWithoutElevation = "Toque para ver a FC de cada km."
}
