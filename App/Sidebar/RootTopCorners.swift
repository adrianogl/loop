import SwiftUI

struct RootTopCorners: View {
    let showsToggle: Bool
    let showsWordmark: Bool
    let showsProfile: Bool
    let openPanel: () -> Void
    let openProfile: () -> Void
    @Environment(AppModel.self) private var model

    private typealias C = SidebarConstants

    var body: some View {
        HStack(spacing: DSSpacing.s2) {
            if showsToggle {
                SidebarToggleButton(isOpen: false, action: openPanel)
                    .transition(.opacity)
            }
            if showsWordmark {
                LoopWordmark(size: C.cornerWordmarkSize)
                    .introLandingTarget()
                    .accessibilityLabel(LoopWordmarkConstants.name)
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
            NoticeBellButton()
            if showsProfile {
                Button(action: openProfile) {
                    ProfileAvatar(image: model.profilePhoto.image, name: model.account.user?.name, size: ProfileConstants.smallSize, attention: model.moreNeedsAttention)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(ProfileText.openProfile)
            }
        }
        .frame(height: C.cornerHeight)
        .padding(.horizontal, BrandConstants.screenPadding)
        .padding(.top, C.cornerTop)
        .animation(.smooth, value: showsWordmark)
        .animation(.smooth, value: showsToggle)
    }
}
