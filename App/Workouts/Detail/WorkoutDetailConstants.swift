import CoreGraphics
import Foundation
import WorkoutAnalysis

enum WorkoutDetailConstants {
    static let tagSymbolWidth: Double = 14
    static let tagFixSymbol = "!"
    static let tagGoodSymbol = "↗\u{FE0E}"
    static let tagExpectedSymbol = "="
    static let missingValue = "—"
    static let notFoundTitle = "Treino não encontrado"
    static let notFoundText = "Ele pode ter sido apagado ou ainda não chegou neste aparelho."
    static let heartRateFormat = "%d bpm"
    static let similarDistanceTolerance = 0.2
    static let similarRunWindowDays = 90.0
    static let secondsPerDay = 86_400.0
    static let barDomainPadding = 0.08
    static let maxComparisons = 4
    static let repeatLabelPrefix = "Tiro"
    static let blockLabelPrefix = "Bloco"
    static let labelColumnWidth: CGFloat = 122
    static let stridePaceSpacing: CGFloat = 5
    static let minimumSpanRatio = 0.05
    static let minimumBandRatio = 0.01
    static let bandShare = 0.4
    static let bandOpacity = 0.45
    static let bandRadius: CGFloat = 3
    static let markHeight: CGFloat = 18
    static let markWidth: CGFloat = 4
    static let flatMarkWidth: CGFloat = 10
    static let flatLineWidth: CGFloat = 1.5
    static let labelScale = 0.8
    static let blockValueSize: CGFloat = 20
    static let kilometerValueSize: CGFloat = 15
    static let stridePaceSize: CGFloat = 13
    static let lapIndexWidth: CGFloat = 22
    static let lapHeartRateWidth: CGFloat = 64
    static let legendSwatch: CGFloat = 14
    static let notExecutedOpacity = 0.4
    static let blockHeartRateFormat = "FC %d"
    static let fasterHint = "mais rápido →"
    static let kilometerIndent: CGFloat = 14
    static let climbFormat = "↑%d m"
    static let descentFormat = "↓%d m"
    static let flatPaceLabel = "no plano"
    static let flatMinimumGap = 2.0
    static let legendTarget = "alvo"
    static let legendActual = "você"
    static let legendFlat = "sem o desnível"
    static let valueColumnWidth: CGFloat = 66
    static let barHeight: CGFloat = 10
    static let comparisonValueWidth: CGFloat = 58
    static let maxChartPoints = 600
    static let secondsPerMinute = 60.0
    static let altitudeDomainPadding = 3.0
    static let routeFramePadding = 0.18
    static let routeMinimumSpan = 400.0
    static let altitudeStart = "km 0"
    static let altitudeFormat = "Altimetria · %d m de variação"
    static let mapHeight: CGFloat = 220
    static let altitudeHeight: CGFloat = 64
    static let routeLineWidth: CGFloat = 3.5
    static let routeMarkerSize: CGFloat = 12
    static let zoneBarHeight: CGFloat = 12
    static let altitudeFillOpacity = 0.25
    static let zoneCount = 5
    static let onDeviceCaption = "texto gerado no aparelho"
    static let rulerRange = 100...180
    static let rulerTopMargin = 10
    static let rulerBarHeight: CGFloat = 16
    static let rulerBarCornerRadius: CGFloat = 6
    static let rulerTickHeight: CGFloat = 5
    static let rulerScaleHeight: CGFloat = 22
    static let rulerWatchTitle = "Relógio (Garmin)"
    static let rulerThresholdTitle = "Pelo limiar (%d bpm)"
    static let rulerMissingThreshold = "sem FC de limiar no Garmin"
    static let rulerTimeSeparator = " · "

    static let effectTitle = "Efeito do treino"
    static let effectLabels: [String: String] = [
        "AEROBIC_BASE": "Base aeróbica",
        "TEMPO": "Tempo",
        "LACTATE_THRESHOLD": "Limiar de lactato",
        "VO2MAX": "Estímulo de VO2 máx.",
        "ANAEROBIC_CAPACITY": "Capacidade anaeróbica",
        "SPEED": "Velocidade",
        "RECOVERY": "Recuperação",
    ]
    static let effectLevels = ["sem efeito", "efeito pequeno", "manutenção", "melhora", "grande melhora", "excessivo"]
    static let effectHighZones = "em Z4–Z5"
    static let effectAerobicShort = "aeróbico"
    static let effectAnaerobicShort = "anaeróbico"
    static let sectionPlan = "Planejado × feito"
    static let effectEmpty = "O Garmin não mandou o Training Effect deste treino."
    static let highZoneIndices = [3, 4]
    static let analysisTitle = "Análise"
    static let analysisNegativeMark = "!"
    static let analysisPositiveMark = "↗\u{FE0E}"
    static let analysisExpectedMark = "="
    static let analysisMarkWidth: Double = 14
    static let analysisExpected = "Dentro do esperado"
    static let analysisNone = "Nenhum"
    static let shareTitle = "Compartilhar"
    static let shareSymbol = "square.and.arrow.up"
    static let actionsTitle = "Ações"
    static let actionsSymbol = "ellipsis.circle"
    static let sectionBlocks = "Blocos"
    static let sectionSplits = "Parciais"
    static let sectionZones = "Tempo em zona de FC"
    static let sectionRoute = "Percurso"
    static let sectionComparison = "Treinos parecidos"
    static let groupRoute = "Percurso"
    static let groupHistory = "Histórico"
    static let groupChips: [WorkoutDetailSection: String] = [
        .blocks: sectionBlocks,
        .effortGroup: SessionEffortConstants.title,
        .routeGroup: "Percurso",
        .historyGroup: "Histórico",
    ]
    static let chipSpacing: CGFloat = 6
    static let scoreDisclosureTitle = "Como a nota foi calculada"
    static let comparisonHeader = "Treino"
    static let structureMissingTitle = "Estrutura do treino ainda não baixada"
    static let structureMissingText = "Os blocos abaixo são os quilômetros do registro. A próxima sincronização baixa a estrutura e refaz a leitura."
    static let rowPadding = 10.0
    static let similarChartPadding = 4.0
    static let similarChartMinimumRuns = 2
    static let similarChartHeight: CGFloat = 130
    static let similarChartAccessibility = "Pace médio dos treinos parecidos, do mais antigo ao atual, com a FC média embaixo"
    static let dotColumnWidth: CGFloat = 16
    static let visibleAnalysisEntries = 4
    static let feedbackMaxWidth: CGFloat = 640
    static let tagFix = "Corrigir"
    static let tagGood = "Bom"
    static let tagExpected = "No esperado"
    static let nextTag = "Para o próximo"
    static let showMoreFormat = "Mostrar mais %d"
    static let showLess = "Mostrar menos"
    static let windSpeedFormat = "%d km/h"
    static let headwindSymbol = "arrow.down"
    static let tailwindSymbol = "arrow.up"
    static let headwindLabel = "contra"
    static let tailwindLabel = "a favor"
    static let calmPaceLabel = "sem vento"
    static let expectedKinds: Set<FindingKind> = [.blockInTarget, .steadyPace, .climbSlower, .descentFaster, .windAgainst]
    static let aboveExpectedTitle = "Acima do esperado"
    static let aboveExpectedSymbol = "arrow.up.right"
    static let aboveExpectedToday = "hoje"
    static let aboveExpectedBeforeFormat = "últimos %d"
    static let aboveExpectedValueFormat = "%d bpm"
    static let aboveExpectedLabelWidth: Double = 70
    static let aboveExpectedValueWidth: Double = 62
    static let aboveExpectedBarHeight: Double = 8
    static let aboveExpectedTitles: [AboveExpectedKind: String] = [
        .heartRateAtPace: "FC no mesmo ritmo",
        .recoveryDrop: "Queda de FC na recuperação",
    ]
    static let aboveExpectedReplaces: [AboveExpectedKind: FindingKind] = [
        .heartRateAtPace: .lowerHeartRateThanBefore,
        .recoveryDrop: .goodRecovery,
    ]
}
