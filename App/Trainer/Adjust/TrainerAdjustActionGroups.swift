import Insights
import SwiftUI

struct TrainerAdjustActionGroups: View {
    let selected: TrainerAdjustChip?
    let workout: TrainerWorkout?
    let onSelect: (TrainerAdjustChip) -> Void

    private typealias C = TrainerAdjustConstants
    private typealias T = TrainerAdjustText

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: DSSpacing.s3) {
                ForEach(TrainerAdjustGroup.allCases) { group in
                    card(group).frame(minWidth: C.groupMinWidth)
                }
            }
            VStack(spacing: DSSpacing.s3) {
                ForEach(TrainerAdjustGroup.allCases) { card($0) }
            }
        }
    }

    private func card(_ group: TrainerAdjustGroup) -> some View {
        let chips = C.groups[group] ?? []
        return VStack(alignment: .leading, spacing: 0) {
            DSCardLabel(T.groupTitle(group)).padding(.bottom, DSSpacing.s1)
            ForEach(Array(chips.enumerated()), id: \.element) { index, chip in
                if index > 0 { Divider().overlay(BrandColors.line) }
                Button { onSelect(chip) } label: {
                    DSRow(title: T.chip(chip), subtitle: T.chipDetail(chip, workout: workout)) {
                        if chip == selected {
                            Image(systemName: C.selectedSymbol).foregroundStyle(BrandColors.accent)
                        }
                    }
                    .padding(.vertical, DSSpacing.s3)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chip == selected ? .isSelected : [])
            }
        }
        .brandCard()
    }
}
