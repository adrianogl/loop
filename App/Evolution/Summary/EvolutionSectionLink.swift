import SwiftUI

struct EvolutionSectionLink: View {
    let title: String
    let route: EvolutionRoute?

    var body: some View {
        if let route {
            NavigationLink(value: route) {
                HStack(spacing: DSSpacing.s2) {
                    DSSectionTitle(title)
                    Image(systemName: DSLaneConstants.chevron)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandColors.dim)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: DSButtonConstants.textHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cardLink)
        } else {
            DSSectionTitle(title)
        }
    }
}
