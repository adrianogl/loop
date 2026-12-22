import CoreGraphics

enum TrainerWeekPaneConstants {
    static let width: CGFloat = 380
    static let splitMinimumWidth: CGFloat = width + DSTwoColumnsConstants.minimumWidth + BrandConstants.screenPadding * 2
    static let selectionOutset: CGFloat = 10
    static let scoreMinimumWidth: CGFloat = 28
    static let dayFormat = "%@ %d"
    static let scoreAccessibilityFormat = "nota %d"
}
