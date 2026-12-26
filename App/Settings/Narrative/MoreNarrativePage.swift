import SwiftUI

struct MoreNarrativePage: View {
    @Environment(AppModel.self) private var model
    @AppStorage(DetailedNarrativeConstants.enabledKey) private var isOn = false

    var body: some View {
        let gemini = model.gemini
        TrainerPlanPageFrame(title: MoreText.narrative) {
            GeminiKeyCard(
                hasKey: gemini.hasKey, pause: gemini.pause?.reason, isOn: $isOn, save: { await gemini.save($0) }, remove: { gemini.removeKey() }
            )
            NarrativeSharingLists()
            if gemini.hasKey {
                GeminiSpendingView(spending: gemini.spending)
                GeminiCreditForm(credit: gemini.credit) { gemini.setCredit($0) }
                Text(GeminiSpendingConstants.footer).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: isOn) { changed() }
        .onChange(of: gemini.hasKey) { changed() }
    }

    private func changed() {
        model.gemini.refresh()
        model.narratives.requestAutomatic()
        model.remoteSync.scheduleSync()
    }
}

struct NarrativeSharingLists: View {
    private typealias T = NarrativeSettingsText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            list(T.sentTitle, T.sent)
            list(T.keptTitle, T.kept)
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
