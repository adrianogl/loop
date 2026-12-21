import SwiftUI

struct LicensesSection: View {
    var body: some View {
        DSLaneGroup(title: LicensesConstants.title) {
            NavigationLink(value: MorePage.license) {
                DSLane(title: LicensesConstants.bodyMapTitle, detail: LicensesConstants.bodyMapSource, value: LicensesConstants.mit, color: BrandColors.dim, style: .text, showsChevron: true)
            }
            .buttonStyle(.plain)
        }
        Text(LicensesConstants.summary + ".").font(.footnote).foregroundStyle(BrandColors.dim)
    }
}

struct MoreLicensePage: View {
    var body: some View {
        TrainerPlanPageFrame(title: LicensesConstants.bodyMapTitle) {
            Text(LicensesConstants.bodyMapSource + MoreText.separator + LicensesConstants.mit).font(.caption).foregroundStyle(BrandColors.dim)
            Text(LicensesConstants.bodyMapLicense)
                .font(.footnote)
                .foregroundStyle(BrandColors.text)
                .textSelection(.enabled)
        }
    }
}
