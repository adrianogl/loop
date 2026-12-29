import CoreGraphics

struct CourseEditorLayout: Equatable {
    private typealias C = CourseEditorConstants

    let isWide: Bool
    let panelWidth: CGFloat
    let mapHeight: CGFloat

    init(size: CGSize, isAccessibilitySize: Bool) {
        let width = size.width - BrandConstants.screenPadding * 2
        panelWidth = isAccessibilitySize ? C.accessibilityPanelWidth : C.panelWidth
        isWide = size.width > size.height && width >= C.minimumMapWidth + C.columnSpacing + panelWidth
        let available = size.height - BrandConstants.screenPadding * 2
        let share = size.width < C.phoneMaximumWidth ? C.phoneMapViewportShare : C.mapViewportShare
        mapHeight = max(isWide ? available : min(width, size.height * share), C.minimumMapHeight)
    }
}
