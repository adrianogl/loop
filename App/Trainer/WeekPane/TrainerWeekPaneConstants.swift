import CoreGraphics

enum TrainerWeekPaneConstants {
    static let minimumWidth: CGFloat = 400
    static let maximumWidth: CGFloat = 440
    static let dividerWidth: CGFloat = 1
    static let detailMinimumWidth: CGFloat = DSTwoColumnsConstants.minimumWidth + BrandConstants.screenPadding * 2 + dividerWidth
    static let splitMinimumWidth: CGFloat = minimumWidth + detailMinimumWidth
    static let twoColumnsMinimumWidth: CGFloat = 820
    static let headerHeight: CGFloat = 48
    static let headlineSize: CGFloat = 20
}
