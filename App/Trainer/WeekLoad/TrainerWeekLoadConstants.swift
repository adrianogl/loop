import CoreGraphics

enum TrainerWeekLoadConstants {
    static let title = "Carga da semana"
    static let volumeTitle = "Volume"
    static let scale = "/10"
    static let plannedFormat = "prevista %d"
    static let averageFormat = "média das últimas 8 semanas: %d"
    static let separator = " · "
    static let kilometerSuffix = " km"
    static let plannedVolumeFormat = " de %@ km"
    static let scoreSize: CGFloat = 34
    static let volumeSize: CGFloat = 24
    static let barHeight: CGFloat = 9
    static let barSpacing: CGFloat = 3
    static let markerWidth: CGFloat = 3
    static let markerHeight: CGFloat = 17
    static let markerHalo: CGFloat = 2
    static let legendMarkerHeight: CGFloat = 11
    static let segments = 10
    static let numberScale = 0.7
    static let legendScale = 0.8
}
