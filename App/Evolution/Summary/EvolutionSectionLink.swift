import SwiftUI

struct EvolutionSectionLink: View {
    let title: String
    let route: EvolutionRoute?
    var explanation: [DSExplanationItem] = []
    @State var isExplained = false

    var body: some View {
        if !explanation.isEmpty, let route {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                HStack(spacing: DSSpacing.s2) {
                    NavigationLink(value: route) {
                        Text(title).font(.headline).foregroundStyle(BrandColors.text)
                            .frame(minHeight: DSButtonConstants.textHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.cardLink)
                    .accessibilityAddTraits(.isHeader)
                    DSExplanationButton(subject: title, isOpen: $isExplained)
                    NavigationLink(value: route) {
                        HStack(spacing: 0) {
                            Spacer(minLength: 0)
                            chevron
                        }
                        .frame(minHeight: DSButtonConstants.textHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cardLink)
                    .accessibilityHidden(true)
                }
                if isExplained { DSExplanationText(items: explanation) }
            }
        } else if let route {
            NavigationLink(value: route) {
                HStack(spacing: DSSpacing.s2) {
                    DSSectionTitle(title)
                    chevron
                }
                .frame(minHeight: DSButtonConstants.textHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cardLink)
        } else {
            DSSectionTitle(title)
        }
    }

    private var chevron: some View {
        Image(systemName: DSLaneConstants.chevron)
            .font(.caption.weight(.semibold))
            .foregroundStyle(BrandColors.dim)
            .accessibilityHidden(true)
    }
}
