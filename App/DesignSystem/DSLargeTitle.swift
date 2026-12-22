import SwiftUI

struct DSLargeTitle: ViewModifier {
    let title: String
    let subtitle: String?

    @Environment(\.horizontalSizeClass) private var sizeClass

    @ViewBuilder
    func body(content: Content) -> some View {
        if sizeClass == .regular {
            content
        } else if let subtitle {
            titled(content).navigationSubtitle(subtitle)
        } else {
            titled(content)
        }
    }

    private func titled(_ content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.large)
            .toolbarVisibility(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { TabWordmark() }
                    .sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .topBarTrailing) { NoticeBellButton() }
                    .sharedBackgroundVisibility(.hidden)
            }
    }
}

extension View {
    func dsLargeTitle(_ title: String, subtitle: String? = nil) -> some View {
        modifier(DSLargeTitle(title: title, subtitle: subtitle))
    }
}
