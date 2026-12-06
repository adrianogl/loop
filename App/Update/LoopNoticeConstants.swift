import CoreGraphics
import Foundation

enum LoopNoticeConstants {
    static let legacyBundleId = "dev.aglv.training"
    static let urlScheme = "https"
    static let hideDays = 3
    static let notifyHour = 8
    static let notificationId = "loop-app"
    static let deepLink = DeepLinkConstants.today
    static let dismissedAtDefaultsKey = "loopNotice.dismissedAt"
    static let firstSeenDefaultsKey = "loopNotice.firstSeen"
    static let stepBadgeSize: CGFloat = 22
    static let stepNumberSize: CGFloat = 12
    static let moreIcon = "arrow.down.app.fill"
}
