import SwiftUI

struct LicensesSection: View {
    var body: some View {
        Section {
            DisclosureGroup {
                Text(LicensesConstants.bodyMapLicense)
                    .font(.footnote)
                    .foregroundStyle(BrandColors.dim)
                    .textSelection(.enabled)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(LicensesConstants.bodyMapTitle).foregroundStyle(BrandColors.text)
                    Text(LicensesConstants.bodyMapSource + MoreText.separator + LicensesConstants.mit).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
        } header: {
            DSSectionTitle(LicensesConstants.title)
        } footer: {
            Text(LicensesConstants.summary + ".")
        }
    }
}
