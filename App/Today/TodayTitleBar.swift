import SwiftUI

struct TodayTitleBar: ViewModifier {
    let title: String
    let showsWordmark: Bool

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
                    if showsWordmark {
                        ToolbarItem(placement: .topBarLeading) {
                            LoopWordmark(size: TodayConstants.titleWordmarkSize)
                                .fixedSize()
                                .introLandingTarget()
                                .accessibilityLabel(title)
                                .accessibilityAddTraits(.isHeader)
                        }
                        .sharedBackgroundVisibility(.hidden)
                    }
                    ToolbarItem(placement: .topBarTrailing) { NoticeBellButton() }
                }
        }
    }
}

extension View {
    func todayTitleBar(_ title: String = TodayConstants.todayTitle, showsWordmark: Bool = false) -> some View {
        modifier(TodayTitleBar(title: title, showsWordmark: showsWordmark))
    }
}
