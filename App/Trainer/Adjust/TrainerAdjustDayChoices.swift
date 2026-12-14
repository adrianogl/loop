import SwiftUI
import TrainingCore

struct TrainerAdjustDayChoices: View {
    let rows: [TrainerAdjustRow]
    @Binding var keptDays: Set<Day>

    private typealias T = TrainerAdjustText
    private typealias C = TrainerAdjustConstants

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                let kept = keptDays.contains(row.day)
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    if index > 0 { Rectangle().fill(BrandColors.line).frame(height: 1) }
                    HStack(alignment: .top, spacing: DSSpacing.s2) {
                        Text(row.label).font(.footnote.weight(.bold)).foregroundStyle(BrandColors.text)
                            .frame(width: C.dayColumnWidth, alignment: .leading)
                        cell(row.before, chosen: kept, accent: false)
                        Image(systemName: C.changeSymbol).font(.caption2).foregroundStyle(BrandColors.dim)
                        cell(row.after, chosen: !kept, accent: true)
                    }
                    if let reason = row.reason {
                        Text(reason).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: DSSpacing.s2) {
                        choice(T.acceptDay, selected: !kept) { keptDays.remove(row.day) }
                        choice(T.keepDay, selected: kept) { keptDays.insert(row.day) }
                    }
                }
                .padding(.vertical, DSSpacing.s2)
            }
        }
    }

    private func cell(_ cell: TrainerAdjustCell, chosen: Bool, accent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(cell.title).font(.footnote)
                .foregroundStyle(chosen ? (accent ? BrandColors.accent : BrandColors.text) : BrandColors.dim)
                .strikethrough(!chosen, color: BrandColors.dim)
            if !cell.detail.isEmpty {
                Text(cell.detail).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
        .opacity(chosen ? 1 : C.keptCellOpacity)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func choice(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: C.choiceIconSpacing) {
                Image(systemName: selected ? C.selectedSymbol : C.unselectedSymbol).font(.caption)
                Text(title).font(.caption.weight(.semibold))
            }
            .padding(.horizontal, DSSpacing.s3)
            .padding(.vertical, DSSpacing.s2)
            .foregroundStyle(selected ? BrandColors.accent : BrandColors.dim)
            .background(Capsule().fill(selected ? BrandColors.accent.opacity(C.choiceFillOpacity) : Color.clear))
            .overlay(Capsule().strokeBorder(selected ? BrandColors.accent.opacity(C.choiceBorderOpacity) : BrandColors.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
