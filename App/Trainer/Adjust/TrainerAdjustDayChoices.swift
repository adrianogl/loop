import SwiftUI
import LoopCore

struct TrainerAdjustDayChoices: View {
    let rows: [TrainerAdjustRow]
    @Binding var keptDays: Set<Day>

    private typealias T = TrainerAdjustText

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                let kept = keptDays.contains(row.day)
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    HStack(alignment: .center, spacing: DSSpacing.s2) {
                        TrainerAdjustChangeLine(row: row, kept: kept)
                        Spacer(minLength: DSSpacing.s1)
                        choice(T.acceptDay, selected: !kept) { keptDays.remove(row.day) }
                        choice(T.keepDay, selected: kept) { keptDays.insert(row.day) }
                    }
                    if let reason = row.reason {
                        Text(reason).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, DSSpacing.s3)
                .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            }
        }
    }

    private func choice(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(selected ? .bold : .medium))
                .foregroundStyle(selected ? BrandColors.onAccent : BrandColors.dim)
                .padding(.horizontal, DSSpacing.s2)
                .frame(minHeight: TrainerAdjustConstants.laneMinHeight)
                .background {
                    if selected {
                        Capsule().fill(BrandColors.accentFill).padding(.vertical, DSSpacing.s2)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct TrainerAdjustChangeLine: View {
    let row: TrainerAdjustRow
    var kept = false

    var body: some View {
        let unchanged = row.before.title == row.after.title
        let after = unchanged ? Text(TrainerAdjustText.staysSuffix).foregroundStyle(BrandColors.dim)
            : Text(TrainerAdjustText.arrow).foregroundStyle(BrandColors.dim) + Text(row.after.title).fontWeight(.semibold).foregroundStyle(kept ? BrandColors.dim : BrandColors.text)
        (Text(row.label + " ").foregroundStyle(BrandColors.dim) + Text(row.before.title).foregroundStyle(BrandColors.text) + after)
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
    }
}
