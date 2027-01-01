import CoreGraphics

struct CourseMapPageLayout: Equatable {
    private typealias C = CourseMapPageConstants

    let isSideBySide: Bool
    let hasTwoColumns: Bool
    let panelWidth: CGFloat
    let mapHeight: CGFloat

    init(size: CGSize, topInset: CGFloat = 0, bottomInset: CGFloat = 0, isAccessibilitySize: Bool) {
        let isWide = size.width >= C.twoColumnsMinimumWidth
        isSideBySide = size.width > size.height
        hasTwoColumns = !isSideBySide && isWide && !isAccessibilitySize
        panelWidth = min(C.panelWidth, size.width * C.panelMaximumShare)
        let share = isAccessibilitySize ? C.accessibilityMapShare : isWide ? C.padMapShare : C.phoneMapShare
        mapHeight = max((size.height + topInset + bottomInset) * share - topInset, 0)
    }
}
