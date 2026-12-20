import SwiftUI

struct TodayTitleBar: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass

    @ViewBuilder
    func body(content: Content) -> some View {
        if sizeClass == .regular {
            content
        } else {
            content
                .navigationTitle(TodayConstants.todayTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarVisibility(.visible, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
                    ToolbarItem(placement: .topBarTrailing) { NoticeBellButton() }
                }
        }
    }
}

extension View {
    func todayTitleBar() -> some View {
        modifier(TodayTitleBar())
    }
}
