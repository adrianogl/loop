import SwiftUI

enum TrainerZoneGuideConstants {
    static let headlineSize: CGFloat = 22
    static let title = "Zonas e ritmos"
    static let paceMode = "Ritmo"
    static let heartRateMode = "FC"
    static let changeStart = "início"
    static let changeEqual = "= igual em 6 sem."
    static let changeFormat = "%@ %d s em 6 sem."
    static let fasterMark = "▲"
    static let slowerMark = "▼"
    static let gapFormat = "Faltam %d s para a meta."
    static let onGoal = "Na meta."
    static let noGoal = "Sem meta de limiar."
    static let goalLine = "limiar da meta %@"
    static let thresholdCaption = "limiar"
    static let noThresholdValue = "–"
    static let noThresholdHeadline = "Sem limiar do relógio ainda."
    static let noThresholdDetail = "As zonas usam os paces do plano até ele chegar."
    static let insideSuffix = " no alvo"
    static let partsSeparator = "; "
    static let listSeparator = ", "
    static let lastSeparator = " e "
    static let period = "."
    static let insideMark = "✓"
    static let outsideMark = "▼"
    static let tableTitle = "Alvo e seu"
    static let chartLegend = "faixa = alvo · linha = você · toque numa semana para ver"
    static let footnote = "Seu pace e sua FC: média das últimas 12 semanas."
    static let bandOpacityNeutral = 0.35
    static let dimLineOpacity = 0.35
    static let bigNumberSize: CGFloat = 64
    static let modeOptions: [DSSegmentOption<TrainerZoneChartMode>] = [
        DSSegmentOption(value: .pace, title: paceMode, isEnabled: true),
        DSSegmentOption(value: .heartRate, title: heartRateMode, isEnabled: true),
    ]
    static let noThreshold = "Sem limiar do relógio ainda: as faixas de FC aparecem depois do primeiro treino com FC."
    static let slower = "%d s lento"
    static let faster = "%d s rápido"
    static let above = "%d acima"
    static let below = "%d abaixo"
    static let empty = "—"
    static let shownZone = "%@, aparece no gráfico"
    static let hiddenZone = "%@, escondida no gráfico"
    static let weekLabel = "Semana de %d/%d"
    static let weekAxis = "Semana"
    static let valueAxis = "Valor"
    static let names: [Int: String] = [1: "trote", 2: "rodagem", 3: "maratona", 4: "limiar", 5: "VO2"]
    static let defaultZones: Set<Int> = [4]
    static let zones = Array(1...5)
    static let openPaceSeconds = 30.0
    static let openHeartRate = 12
    static let chartHeight: CGFloat = 200
    static let chipHeight: CGFloat = 44
    static let chipBorder: CGFloat = 1.5
    static let lineWidth: CGFloat = 2.5
    static let pointSize: CGFloat = 70
    static let goalDash: [CGFloat] = [5, 4]
    static let selectionOpacity = 0.25
    static let paceAxisPadding = 3.0
    static let heartRateAxisPadding = 2.0
    static let axisStep = 5.0
}
