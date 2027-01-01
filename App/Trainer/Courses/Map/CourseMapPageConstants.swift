import CoreGraphics
import SwiftUI

enum CourseMapPageConstants {
    static let expandSymbol = "arrow.up.left.and.arrow.down.right"
    static let closeSymbol = "xmark"
    static let buttonSize: CGFloat = 44
    static let buttonInset: CGFloat = 10
    static let shadowOpacity = 0.25
    static let shadowRadius: CGFloat = 3
    static let shadowOffset: CGFloat = 1
    static let headerSpacing: CGFloat = 12
    static let titlePadding: CGFloat = 16

    static let panelWidth: CGFloat = 460
    static let panelMaximumShare: CGFloat = 0.45
    static let twoColumnsMinimumWidth: CGFloat = 680
    static let phoneMapShare: CGFloat = 0.46
    static let padMapShare: CGFloat = 0.66
    static let accessibilityMapShare: CGFloat = 0.34
    static let columnSpacing: CGFloat = 28
    static let widePanelPadding: CGFloat = 24

    static let chartHeight: CGFloat = 130
    static let wideChartHeight: CGFloat = 170
    static let largestHeaderType = DynamicTypeSize.accessibility1
    static let largestChartType = DynamicTypeSize.xLarge
    static let highlightOpacity = 0.2
    static let cursorLineWidth: CGFloat = 2
    static let cursorDotSize: CGFloat = 12
    static let cursorDotBorder: CGFloat = 2
    static let tickStepsKilometers = [0.1, 0.2, 0.5, 1, 2, 5, 10, 20]
    static let tickWidth: CGFloat = 44
    static let maximumTicks = 7.0
    static let lastTickShare = 0.16
    static let minimumLevelGap = 1.0

    static let adjustStepsMeters = [50.0, 100, 200, 500, 1_000]
    static let adjustCount = 30.0

    static let mapCursorSize: CGFloat = 18
    static let mapCursorBorder: CGFloat = 3
    static let dimmedOpacity = 0.55
    static let headerMapInset: CGFloat = 60
    static let minimumFrameMeters = 300.0
    static let cameraSeconds = 0.45

    static let kilometerMarkSize: CGFloat = 22
    static let kilometerMarkFont: CGFloat = 12
    static let kilometerMarkBorder: CGFloat = 1.2
    static let kilometerMarkOffset = 22.0
    static let kilometerMarkClearance = 17.0
    static let kilometerMarkSpacing = 28.0
    static let kilometerMarkMinimumGap = 40.0
    static let kilometerSteps = [1, 2, 5, 10, 20]
    static let directionMeters = 30.0
    static let minimumOverlapMeters = 1.0

    static let stageBarWidth: CGFloat = 8
    static let stageSpacing: CGFloat = 12
    static let stagePadding: CGFloat = 9
    static let stageInset: CGFloat = 10
}
