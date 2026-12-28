import CoreGraphics
import Insights

enum EvolutionVolumeConstants {
    static let daysPerWeek = 7
    static let recentMonthDays = 30
    static let monthsPerYear = 12
    static let lightName = "Leve"
    static let title = "Volume"
    static let storageKey = "evolucao-volume"
    static let spanTitles: [EvolutionVolumeSpan: String] = [.week: "Semana", .month: "Mês"]
    static let recentFormats: [EvolutionVolumeSpan: String] = [.week: "Últimos 7 dias", .month: "Últimos 30 dias"]
    static let averageFormat = "%@ · média %@ km"
    static let kilometersFormat = "%@ km"
    static let plannedFormat = "%@/%@ km"
    static let monthFormat = "MMM"
    static let accessibilityFormat = "Semana de %@: %@"
    static let accessibilityMonthFormat = "%@: %@"
    static let valueSize: CGFloat = 26
    static let pickerWidth: CGFloat = 150
    static let visibleWeeks: CGFloat = 7.5
    static let visibleMonths: CGFloat = 6
    static let visibleBarsLargeType: CGFloat = 3.5
    static let barsHeight: CGFloat = 56
    static let barCorner: CGFloat = 3
    static let barSpacing: CGFloat = 6
    static let minimumBar: CGFloat = 2
    static let lightOpacity = 0.5
    static let outlineWidth: CGFloat = 1.5
    static let outlineDash: [CGFloat] = [3, 3]
    static let phaseLineHeight: CGFloat = 3
    static let phaseTop: CGFloat = 6
    static let closedStartPeriods: Set<MetricPeriod> = [.sixMonths, .oneYear, .twoYears]
    static let labelScale = 0.7
}
