import CoreGraphics
import Insights

enum EvolutionZonesConstants {
    static let title = "Tempo por zona"
    static let empty = "Sem corridas com FC neste período."
    static let easy = "do tempo em Z1 e Z2"
    static let comparedFormat = "%@, %@ e agora"
    static let beforeCaptions: [MetricPeriod: String] = [
        .plan: "antes do plano", .sixMonths: "6 meses antes", .oneYear: "1 ano antes", .twoYears: "2 anos antes",
    ]
    static let nowLegend = "agora"
    static let beforeLegends: [MetricPeriod: String] = [
        .plan: "antes do plano", .sixMonths: "6 meses anteriores", .oneYear: "ano anterior", .twoYears: "2 anos anteriores",
    ]
    static let trendWords: [IndicatorTrend: String] = [.better: "melhorou", .worse: "piorou", .same: "estável"]
    static let percentFormat = "%d%%"
    static let zoneFormat = "Z%d"
    static let accessibilityNowFormat = "Zona %d: %d%%"
    static let accessibilityShiftFormat = "Zona %d: de %d%% para %d%%"
    static let arrow = "→"
    static let scales: [EvolutionZoneScale] = [
        EvolutionZoneScale(maximum: 40, step: 10), EvolutionZoneScale(maximum: 60, step: 20),
        EvolutionZoneScale(maximum: 80, step: 20), EvolutionZoneScale(maximum: 100, step: 25),
    ]
    static let valueSize: CGFloat = 26
    static let rowValueSize: CGFloat = 17
    static let zoneWidth: CGFloat = 24
    static let shiftWidth: CGFloat = 92
    static let nowWidth: CGFloat = 40
    static let arrowWidth: CGFloat = 14
    static let rowHeight: CGFloat = 32
    static let barHeight: CGFloat = 14
    static let barCorner: CGFloat = 3
    static let markerWidth: CGFloat = 2
    static let markerHeight: CGFloat = 22
    static let legendMarkerHeight: CGFloat = 12
    static let legendBarWidth: CGFloat = 16
    static let legendBarHeight: CGFloat = 9
    static let axisHeight: CGFloat = 16
}
