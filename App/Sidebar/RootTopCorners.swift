import SwiftUI

struct RootTopCorners: View {
    let showsWordmark: Bool
    let openProfile: () -> Void
    @Environment(AppModel.self) private var model

    private typealias C = SidebarConstants

    var body: some View {
        HStack(spacing: DSSpacing.s2) {
            if showsWordmark {
                LoopWordmark(size: C.cornerWordmarkSize)
                    .introLandingTarget()
                    .accessibilityLabel(LoopWordmarkConstants.name)
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
            NoticeBellButton()
            Button(action: openProfile) {
                ProfileAvatar(image: model.profilePhoto.image, name: model.account.user?.name, size: ProfileConstants.smallSize, attention: model.moreNeedsAttention)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ProfileText.openProfile)
        }
        .frame(height: C.cornerHeight)
        .padding(.horizontal, BrandConstants.screenPadding)
        .padding(.top, C.cornerTop)
        .animation(.smooth, value: showsWordmark)
    }
}

struct TabBarPlacementReader: ViewModifier {
    @Binding var sidebarOpen: Bool
    @Environment(\.tabBarPlacement) private var placement

    func body(content: Content) -> some View {
        content.onChange(of: placement, initial: true) { _, value in
            sidebarOpen = value == .sidebar
        }
    }
}
