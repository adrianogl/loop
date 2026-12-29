import CoreGraphics
import Metrics

enum CourseEditorConstants {
    static let minimumTapsLoop = 3
    static let minimumTapsOutAndBack = 2
    static let minimumTapsPointToPoint = 2
    static let sameTapMeters = 3.0
    static let sameSpotMeters = 0.5
    static let joinMeters = 15.0
    static let noticedJoinMeters = 100.0
    static let routeTimeout: Duration = .seconds(12)
    static let elevationDelay: Duration = .milliseconds(600)
    static let recentRunLimit = 60

    static let startSpanMeters = 3_000.0
    static let countryLatitude = -14.2
    static let countryLongitude = -52.0
    static let countrySpanDegrees = 40.0

    static let pendingMarkerSize: CGFloat = 10
    static let undoSymbol = "arrow.uturn.backward"
    static let backSymbol = "chevron.backward"

    static let scaleProbe: CGFloat = 20
    static let overlayPadding: CGFloat = 14
    static let legalPadding: CGFloat = 8
    static let hintBottomPadding: CGFloat = 38
    static let toolHeight: CGFloat = 44
    static let panelWidth: CGFloat = 340
    static let accessibilityPanelWidth: CGFloat = 440
    static let minimumMapWidth: CGFloat = 380
    static let columnSpacing: CGFloat = 20
    static let mapViewportShare = 0.52
    static let phoneMapViewportShare = 0.4
    static let phoneMaximumWidth: CGFloat = 500
    static let holdSeconds = 0.35
    static let dragStart: CGFloat = 8
    static let pointReach = 22.0
    static let legReach = 26.0
    static let dimmedOpacity = 0.4
    static let selectedLineWidth: CGFloat = 7
    static let replacedLineWidth: CGFloat = 2.5
    static let replacedDash: [CGFloat] = [0.1, 6]
    static let endSize: CGFloat = 14
    static let pointSize: CGFloat = 22
    static let pointHaloSize: CGFloat = 48
    static let pointHaloOpacity = 0.28
    static let pointLineWidth: CGFloat = 3
    static let toolsWidthShare = 0.55
    static let hintHeightShare = 0.25
    static let minimumMapHeight: CGFloat = 220
    static let climbSize: CGFloat = 26

    static func minimumTaps(_ kind: CourseKind) -> Int {
        switch kind {
        case .loop: minimumTapsLoop
        case .outAndBack: minimumTapsOutAndBack
        case .pointToPoint: minimumTapsPointToPoint
        }
    }
}
