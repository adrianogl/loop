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
    static let accentStrokeOpacity = 0.45
}
