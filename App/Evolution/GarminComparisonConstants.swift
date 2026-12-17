import Foundation

enum GarminComparisonConstants {
    static let name = "Garmin"
    static let loopName = "loop"
    static let todayLabel = "Hoje: loop × Garmin"
    static let fasterThanLoopFormat = "%@ mais rápida que o loop"
    static let slowerThanLoopFormat = "%@ mais lenta que o loop"
    static let equalToLoop = "igual ao loop"
    static let garminFaster = "Garmin mais rápida"
    static let garminSlower = "Garmin mais lenta"
    static let equal = "iguais"
    static let selectionFasterFormat = "Garmin %@ mais rápida"
    static let selectionSlowerFormat = "Garmin %@ mais lenta"
    static let selectionEqual = "Garmin igual ao loop"
    static let rangeFasterFormat = "No período, a Garmin ficou de %@ a %@ mais rápida que o loop."
    static let rangeSlowerFormat = "No período, a Garmin ficou de %@ a %@ mais lenta que o loop."
    static let rangeSingleFasterFormat = "No período, a Garmin ficou %@ mais rápida que o loop."
    static let rangeSingleSlowerFormat = "No período, a Garmin ficou %@ mais lenta que o loop."
    static let rangeEqual = "No período, a Garmin ficou igual ao loop."
    static let rangeMixedFormat = "No período, a diferença variou de %@ mais lenta a %@ mais rápida."
    static let lastYearTitle = "Há 12 meses"
    static let lastYearSelectionTitle = "há 1 ano"
    static let separator = " · "
    static let loopLegend = "loop"
    static let garminLegend = "Garmin"
    static let loopLastYearLegend = "loop, há 1 ano"
    static let garminLastYearLegend = "Garmin, há 1 ano"
    static let loopLastYearOpacity = 0.4
    static let garminLastYearOpacity = 0.45
    static let dash: [CGFloat] = [4, 3]
    static let selectionToleranceDays = 3
    static let secondsPerDay: Double = 86_400
    static let selectionPointSize: CGFloat = 40
}
