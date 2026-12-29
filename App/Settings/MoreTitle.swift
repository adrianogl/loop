import SwiftUI

struct MoreTitle: ViewModifier {
    let regular: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if regular {
            content
                .navigationTitle(AppSection.more.title)
                .toolbarTitleDisplayMode(.inline)
                .toolbar(removing: .title)
        } else {
            content
                .navigationTitle(AppSection.more.title)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}
