import Metrics
import SwiftUI
import WorkoutAnalysis

enum CourseConstants {
    static let weekdayNames = ["segunda", "terça", "quarta", "quinta", "sexta", "sábado", "domingo"]
    static let thumbnailSize: CGFloat = 64
    static let cardRowSpacing: CGFloat = 12
    static let cardTextSpacing: CGFloat = 2
    static let thumbnailInset: CGFloat = 8
    static let thumbnailLineWidth: CGFloat = 3
    static let sparklineWidth: CGFloat = 150
    static let sparklineHeight: CGFloat = 22
    static let summaryMinimumScale: CGFloat = 0.85
    static let detailSpacing: CGFloat = 10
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
    static let altitudeBarGapShare = 0.2
    static let altitudeFillOpacity = 0.18
    static let fastFillOpacity = 0.16
    static let latePartShare = 0.6
    static let markerSize: CGFloat = 14
    static let arrowWidth: CGFloat = 15
    static let arrowHeight: CGFloat = 21
    static let arrowNotch = 0.3
    static let arrowFractions = [0.12, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8]
    static let arrowClearance: CGFloat = 30
    static let arrowCrossingClearance: CGFloat = 16
    static let turnCrossingClearance: CGFloat = 20
    static let startCrossingClearance: CGFloat = 16
    static let arrowMinimumMapWidth: CGFloat = 300
    static let markerBorder: CGFloat = 2
    static let turnMarkerSize: CGFloat = 22
    static let turnSymbolSize: CGFloat = 11
    static let turnSymbol = "arrow.uturn.down"
    static let turnLineWidth: CGFloat = 2
    static let finishMarkerSize: CGFloat = 26
    static let finishSymbolSize: CGFloat = 12
    static let finishSymbol = "flag.fill"
    static let stopMarkerSize: CGFloat = 16
    static let stopMarkerBorder: CGFloat = 4
    static let minimumStopMeters = 10.0
    static let dayMapAspect: CGFloat = 1.8
    static let restLineWidth: CGFloat = 4
    static let restDash: [CGFloat] = [0.5, 7]
    static let casingLineWidth: CGFloat = 9
    static let reachSlackMeters = 0.5
    static let outsideWholeCourseMeters = 1_000.0
    static let minimumMarkedTurnMeters = 250.0
    static let maximumMarkedTurns = 3
    static let changeButtonHeight: CGFloat = 34
    static let cardSpacing: CGFloat = 10
    static let pillSpacing: CGFloat = 6
    static let altitudeSamples = 240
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
