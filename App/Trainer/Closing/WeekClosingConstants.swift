import CoreGraphics
import Foundation

enum WeekClosingConstants {
    static let fileName = "week-closings.json"
    static let blobId = "weekClosings"
    static let syncedStampKey = "weekClosingsSynced"
    static let documentStampKey = "weekClosingsDocument"
    static let maximumWeeks = 26
    static let maximumBytes = 400_000
    static let recentSync: TimeInterval = 3_600
    static let middaySeconds: TimeInterval = 43_200
    static let columnMinimumWidth: CGFloat = 380
    static let columnSpacing: CGFloat = 44
    static let wideMinimumWidth = columnMinimumWidth * 2 + columnSpacing
    static let scoreSize: CGFloat = 52
    static let numberSize: CGFloat = 30
    static let numberScale = 0.7
    static let columnInset: CGFloat = 8
    static let scoreWidth: CGFloat = 26
    static let rangeDash = "–"
    static let unbrokenRangeDash = "\u{2060}–\u{2060}"
    static let distancePattern = #" \d+(,\d+)? km$"#
}
