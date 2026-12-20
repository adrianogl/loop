import SwiftUI

struct InstalledNotice: View {
    let card: InstalledCard
    let open: (URL) -> Void
    let dismiss: () -> Void

    @State private var expanded = false

    private typealias C = AppUpdateConstants

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: BrandConstants.cardCornerRadius, style: .continuous)
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            collapsedRow
            if expanded { details }
        }
        .padding(.horizontal, BrandConstants.cardPadding)
        .padding(.vertical, expanded ? BrandConstants.cardPadding : C.collapsedVertical)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.card, in: shape)
        .overlay { shape.strokeBorder(BrandColors.line, lineWidth: 1) }
    }

    private var collapsedRow: some View {
        Button {
            withAnimation(.snappy) { expanded.toggle() }
        } label: {
            HStack(spacing: DSSpacing.s2) {
                Text(card.version)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrandColors.onAccent)
                    .padding(.horizontal, C.versionPillHorizontal)
                    .padding(.vertical, C.versionPillVertical)
                    .background(BrandColors.accentFill, in: Capsule())
                Text(InstallNoticeText.collapsedLine(card))
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.text)
                    .lineLimit(1)
                Spacer(minLength: DSSpacing.s2)
                CardDisclosure(expanded: expanded)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(InstallNoticeText.collapsedLabel(card))
        .accessibilityValue(expanded ? InstallNoticeText.expandedValue : InstallNoticeText.collapsedValue)
    }

    @ViewBuilder
    private var details: some View {
        let single = card.highlights.count == 1 ? card.highlights.first : nil
        if card.highlights.isEmpty {
            Text(InstallNoticeText.noHighlights)
                .font(.footnote)
                .foregroundStyle(BrandColors.neutralText)
        }
        ForEach(card.highlights, id: \.self) { highlight in
            AppHighlightRow(highlight: highlight, showsLink: single == nil, open: openAndDismiss)
        }
        HStack(spacing: DSSpacing.s4) {
            if let single, let url = single.url, let section = single.section {
                Button(AppUpdateText.open(section)) { openAndDismiss(url) }
                    .buttonStyle(.ds(.primary))
                    .fixedSize()
            }
            Button(InstallNoticeText.dismiss, action: dismiss)
                .buttonStyle(.ds(.text))
        }
    }

    private func openAndDismiss(_ url: URL) {
        open(url)
        dismiss()
    }
}
