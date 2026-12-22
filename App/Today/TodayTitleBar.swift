import SwiftUI

struct TodayTitleBar: ViewModifier {
    let title: String
    let landsIntro: Bool

    @Environment(\.horizontalSizeClass) private var sizeClass

    @ViewBuilder
    func body(content: Content) -> some View {
        if sizeClass == .regular {
            content
        } else {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarVisibility(.visible, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
                    ToolbarItem(placement: .topBarLeading) {
                        wordmark
                            .accessibilityLabel(title)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .sharedBackgroundVisibility(.hidden)
                    ToolbarItem(placement: .topBarTrailing) { NoticeBellButton() }
                        .sharedBackgroundVisibility(.hidden)
                }
        }
    }

    @ViewBuilder
    private var wordmark: some View {
        if landsIntro {
            TabWordmark().introLandingTarget()
        } else {
            TabWordmark()
        }
    }
}

extension View {
    func todayTitleBar(_ title: String = TodayConstants.todayTitle, landsIntro: Bool = false) -> some View {
        modifier(TodayTitleBar(title: title, landsIntro: landsIntro))
    }
}
