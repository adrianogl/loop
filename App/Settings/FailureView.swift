import SwiftUI

struct FailureView: View {
    let failure: SyncFailure
    var onKeyHelp: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DSStatusLine(tone: .bad, text: failure.message)
            if failure.suggestsNewKey {
                Link(FailureViewConstants.newKey, destination: AppConstants.createKeyURL)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BrandColors.accent)
                    .frame(minHeight: DSLaneConstants.minHeight)
            }
            if failure.needsKeyHelp, let onKeyHelp {
                Button(GarminKeyHelpConstants.openLink, action: onKeyHelp)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BrandColors.accent)
                    .buttonStyle(.plain)
                    .frame(minHeight: DSLaneConstants.minHeight)
            }
        }
    }
}
