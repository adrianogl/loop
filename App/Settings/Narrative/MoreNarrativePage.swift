import SwiftUI

struct MoreNarrativePage: View {
    @Environment(AppModel.self) private var model
    @AppStorage(DetailedNarrativeConstants.enabledKey) private var isOn = false

    var body: some View {
        TrainerPlanPageFrame(title: MoreText.narrative) {
            NarrativeSettingsContent(isOn: $isOn)
            if model.account.user?.isAdmin == true { NarrativeSpendingSection(account: model.account) }
        }
        .onChange(of: isOn) {
            model.narratives.requestAutomatic()
            model.remoteSync.scheduleSync()
        }
    }
}

struct NarrativeSettingsContent: View {
    @Binding var isOn: Bool

    private typealias T = NarrativeSettingsText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            Toggle(isOn: $isOn) {
                VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                    Text(T.toggle).font(.body.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Text(T.toggleDetail).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .tint(BrandColors.accentFill)
            .brandCard()
            list(T.sentTitle, T.sent)
            list(T.keptTitle, T.kept)
            Text(T.footer).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func list(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            DSSectionTitle(title).padding(.bottom, DSSpacing.s1)
            ForEach(items, id: \.self) { item in
                if item != items.first { Rectangle().fill(BrandColors.line).frame(height: 1) }
                Text(item)
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, DSLaneConstants.verticalPadding)
            }
        }
        .brandCard()
    }
}
