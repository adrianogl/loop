import CoreGraphics

enum CourseMarksConstants {
    static let crossingReachMeters = 12.0
    static let crossingSpacingMeters = 60.0
    static let passReachMeters = 12.0
    static let samePlaceMeters = passReachMeters * 2
    static let tapReachMeters = 30.0
    static let pathReachMeters = 100.0
    static let movedReachMeters = 30.0
    static let storedShiftMeters = 50.0
    static let passWeight = 0.001
    static let sameSpotMeters = 1.0
    static let maximumListed = 6
    static let maximumTiles = 6
    static let tilesAtOnce = 2
    static let tileStepMeters = 50.0

    static let waterSymbol = "drop.fill"
    static let waterSymbolSize: CGFloat = 11
    static let waterSize: CGFloat = 22
    static let crossingSize: CGFloat = 10
    static let crossingCorner: CGFloat = 2.5
    static let crossingBorder: CGFloat = 2
    static let iconWidth: CGFloat = 22
    static let waterLineWidth: CGFloat = 2
    static let crossingLineWidth: CGFloat = 1
    static let crossingLineShare = 0.28
    static let tapReachPoints: CGFloat = 11
}
