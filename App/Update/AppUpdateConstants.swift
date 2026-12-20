import CoreGraphics
import Foundation

enum AppUpdateConstants {
    static let filePath = "versao.json"
    static let bundledResource = "versao"
    static let checkInterval: TimeInterval = 6 * 60 * 60
    static let notifyHour = 8
    static let notificationId = "app-update"
    static let deepLink = DeepLinkConstants.moreAbout
    static let releaseDefaultsKey = "appUpdate.release"
    static let lastCheckDefaultsKey = "appUpdate.lastCheck"
    static let dismissedDayDefaultsKey = "appUpdate.dismissedDay"
    static let maxNotes = 3
    static let maxSummaryVersions = 3
    static let linkScheme = "loop://"
    static let iconTileSize: CGFloat = 36
    static let iconSize: CGFloat = 17
    static let rowSpacing: CGFloat = 12
    static let accentStrokeOpacity = 0.45
    static let defaultSymbol = "sparkles"
    static let versionPillHorizontal: CGFloat = 8
    static let versionPillVertical: CGFloat = 2
    static let collapsedVertical: CGFloat = 12
}
