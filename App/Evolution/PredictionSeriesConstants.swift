import CoreGraphics

enum PredictionSeriesConstants {
    static let storageKey = "evolucao-previsao-series"
    static let storageSeparator: Character = ","
    static let standard: Set<PredictionSeries> = [.loop, .garmin, .races]
    static let names: [PredictionSeries: String] = [
        .loop: GarminComparisonConstants.loopLegend,
        .garmin: GarminComparisonConstants.garminLegend,
        .loopLastYear: GarminComparisonConstants.loopLastYearLegend,
        .garminLastYear: GarminComparisonConstants.garminLastYearLegend,
        .races: "Provas",
    ]
    static let marks: [PredictionSeries: PredictionSeriesMark] = [
        .loop: .line(dashed: false, width: 2),
        .garmin: .line(dashed: true, width: 2),
        .loopLastYear: .line(dashed: false, width: 1),
        .garminLastYear: .line(dashed: true, width: 1.5),
        .races: .dot,
    ]
    static let buttonHeight: CGFloat = 30
    static let buttonHorizontalPadding: CGFloat = 12
    static let touchVerticalPadding: CGFloat = 7
    static let touchHorizontalPadding: CGFloat = 4
    static let markSpacing: CGFloat = 7
    static let markWidth: CGFloat = 14
    static let markHeight: CGFloat = 12
    static let dotSize: CGFloat = 9
    static let dotLineWidth: CGFloat = 2
    static let markDash: [CGFloat] = [2, 2.5]
    static let onBorderOpacity = 0.22
    static let offBorderOpacity = 0.16
    static let offTextOpacity = 0.7
    static let offMarkOpacity = 0.45
    static let borderWidth: CGFloat = 1
    static let offBorderDash: [CGFloat] = [3, 3]
}
