import SwiftUI

struct MoreHubList: View {
    @Environment(AppModel.self) private var model
    let open: (MoreHubRoute) -> Void

    private typealias C = MoreHubConstants

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSScreenHeader(title: C.title, showsTitleWhenCompact: true) {} trailing: {}
                DSLaneGroup(first: true) {
                    ForEach(MoreHubRoute.allCases) { route in
                        Button { open(route) } label: { row(route) }
                            .buttonStyle(.cardLink)
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
        }
        .background(BrandBackground())
        .todayTitleBar(C.title)
        .task { if !model.trainer.isLoaded { await model.trainer.load() } }
    }

    private func row(_ route: MoreHubRoute) -> some View {
        HStack(spacing: DSSpacing.s3) {
            icon(route)
                .accessibilityHidden(true)
            DSLane(title: route.section.title, detail: detail(route), showsChevron: true)
        }
    }

    @ViewBuilder
    private func icon(_ route: MoreHubRoute) -> some View {
        switch route {
        case .profile:
            ProfileAvatar(image: model.profilePhoto.image, name: model.account.user?.name, size: C.iconSize, attention: model.moreNeedsAttention)
        case .courses:
            Image(systemName: route.section.systemImage)
                .font(.title3)
                .foregroundStyle(BrandColors.accent)
                .frame(width: C.iconSize, height: C.iconSize)
                .background(BrandColors.iconTile, in: .circle)
        }
    }

    private func detail(_ route: MoreHubRoute) -> String {
        switch route {
        case .profile: model.moreNeedsAttention ? MoreText.attention : C.profileDetail
        case .courses: MoreStatus.courses(model.trainer.courseLibrary)
        }
    }
}
