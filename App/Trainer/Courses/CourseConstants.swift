import Metrics
import SwiftUI
import WorkoutAnalysis

enum CourseConstants {
    static let weekdayNames = ["segunda", "terça", "quarta", "quinta", "sexta", "sábado", "domingo"]
    static let thumbnailSize: CGFloat = 64
    static let thumbnailInset: CGFloat = 8
    static let thumbnailLineWidth: CGFloat = 3
    static let sparklineWidth: CGFloat = 150
    static let sparklineHeight: CGFloat = 22
    static let summaryMinimumScale: CGFloat = 0.85
    static let mapHeight: CGFloat = 190
    static let mapLineWidth: CGFloat = 5
    static let mapClimbLineWidth: CGFloat = 7
    static let distanceSize: CGFloat = 40
    static let addSymbol = "plus"
    static let legendSwatchWidth: CGFloat = 14
    static let legendSwatchHeight: CGFloat = 3
    static let altitudeHeight: CGFloat = 56
    static let altitudeBarHeight: CGFloat = 3
    static let altitudeBarGap: CGFloat = 2
    static let altitudeFillOpacity = 0.18
    static let markerSize: CGFloat = 14
    static let arrowSize: CGFloat = 16
    static let arrowFraction = 0.12
    static let changeButtonHeight: CGFloat = 34
    static let cardSpacing: CGFloat = 10
    static let pillSpacing: CGFloat = 6
    static let altitudeSamples = 120
    static let paceSuffix = "/km"
    static let sameTargetMeters = 100.0
    static let reviewSwatchSize: CGFloat = 10
    static let reviewSwatchCorner: CGFloat = 3
    static let reviewPaceWidth: CGFloat = 40
    static let reviewMarkWidth: CGFloat = 16

    static func color(for kind: CourseSegmentKind) -> Color {
        switch kind {
        case .flat: BrandColors.intensityModerate
        case .climb: BrandColors.intensityHard
        case .descent: BrandColors.intensityLight
        }
    }

    static func color(for terrain: CourseTerrain) -> Color {
        switch terrain {
        case .flat: color(for: CourseSegmentKind.flat)
        case .climb: color(for: CourseSegmentKind.climb)
        case .descent: color(for: CourseSegmentKind.descent)
        }
    }

    static func lineWidth(for kind: CourseSegmentKind) -> CGFloat {
        kind == .climb ? mapClimbLineWidth : mapLineWidth
    }

    static func shapeHeight(for kind: CourseSegmentKind) -> Double {
        switch kind {
        case .climb: 0.85
        case .flat: 0.6
        case .descent: 0.4
        }
    }
}
