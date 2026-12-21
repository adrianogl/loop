import SwiftUI

struct WatchChoiceView: View {
    let onChoose: (WatchKind) -> Void
    @State private var selection = WatchKind.garmin

    private typealias C = WatchKindConstants

    var body: some View {
        AccountEntryScroll {
            AccountEntryWordmark()
                .padding(.top, C.choiceTop)
            DSAnswerHeadline(primary: C.choiceTitle, secondary: C.choiceText)
            VStack(spacing: DSSpacing.s2) {
                ForEach(WatchKind.allCases) { kind in
                    WatchChoiceOption(kind: kind, isSelected: selection == kind) { selection = kind }
                }
            }
            Button(C.continueLabel) { onChoose(selection) }.buttonStyle(.ds(.primary))
            Text(C.choiceFooter).font(.caption).foregroundStyle(BrandColors.dim)
        }
    }
}

struct WatchChoiceOption: View {
    let kind: WatchKind
    let isSelected: Bool
    let select: () -> Void

    private typealias C = WatchKindConstants

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: BrandConstants.cardCornerRadius, style: .continuous)
        Button(action: select) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                HStack {
                    Text(kind.title).font(.body.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Spacer()
                    Circle()
                        .strokeBorder(isSelected ? BrandColors.text : BrandColors.dim, lineWidth: isSelected ? C.radioSelectedLine : C.radioLine)
                        .frame(width: C.radioSize, height: C.radioSize)
                }
                Text(kind.detail).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
            .padding(BrandConstants.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BrandColors.card, in: shape)
            .overlay(shape.strokeBorder(isSelected ? BrandColors.text : BrandColors.cardBorder, lineWidth: isSelected ? C.selectedBorder : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

struct WatchKindPicker: View {
    @Binding var selection: WatchKind

    var body: some View {
        VStack(spacing: DSSpacing.s2) {
            ForEach(WatchKind.allCases) { kind in
                Button { selection = kind } label: { option(kind) }.buttonStyle(.cardLink)
            }
        }
    }

    @ViewBuilder
    private func kindIcon(_ kind: WatchKind) -> some View {
        if let brand = kind.brand {
            BrandLogoView(service: brand, size: WatchKindConstants.iconSize)
        } else {
            Image(systemName: kind.symbol)
                .font(.title3)
                .foregroundStyle(BrandColors.text)
                .frame(width: WatchKindConstants.iconSize, height: WatchKindConstants.iconSize)
                .background(BrandColors.track, in: RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous))
        }
    }

    private func option(_ kind: WatchKind) -> some View {
        let isSelected = selection == kind
        let shape = ConcentricRectangle.dsInner
        return HStack(spacing: DSSpacing.s3) {
            kindIcon(kind)
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title).font(.body.weight(.semibold)).foregroundStyle(BrandColors.text)
                Text(kind.detail).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isSelected ? BrandColors.accentFill : BrandColors.dim)
        }
        .padding(DSSpacing.s3)
        .background(BrandColors.card, in: shape)
        .overlay(shape.stroke(isSelected ? BrandColors.accentFill : BrandColors.cardBorder, lineWidth: isSelected ? 2 : 1))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
