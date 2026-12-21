import Insights
import SwiftUI

struct TrainerAdjustActionGroups<Expanded: View>: View {
    let selected: TrainerAdjustChip?
    let workout: TrainerWorkout?
    let onSelect: (TrainerAdjustChip) -> Void
    @ViewBuilder var expanded: Expanded

    private typealias C = TrainerAdjustConstants
    private typealias T = TrainerAdjustText

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(TrainerAdjustGroup.allCases.enumerated()), id: \.element) { index, group in
                DSLaneGroup(title: T.groupTitle(group), first: index == 0) {
                    ForEach(C.groups[group] ?? [], id: \.self) { chip in
                        lane(chip)
                        if chip == selected {
                            expanded
                                .padding(.leading, DSSpacing.s3)
                                .padding(.vertical, DSSpacing.s2)
                                .overlay(alignment: .leading) { Rectangle().fill(BrandColors.text).frame(width: C.expandedBar) }
                                .padding(.leading, DSSpacing.s1)
                                .padding(.bottom, DSSpacing.s2)
                        }
                    }
                }
            }
        }
    }

    private func lane(_ chip: TrainerAdjustChip) -> some View {
        let isSelected = chip == selected
        return Button { onSelect(chip) } label: {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                (Text(T.chip(chip)).font(.subheadline.weight(isSelected ? .bold : .regular)).foregroundStyle(BrandColors.text)
                    + detail(chip))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: DSSpacing.s2)
                if isSelected {
                    Text(DSLaneConstants.checkMark).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.accent)
                } else {
                    CardLinkChevron()
                }
            }
            .padding(.vertical, DSLaneConstants.verticalPadding)
            .frame(minHeight: C.laneMinHeight)
            .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func detail(_ chip: TrainerAdjustChip) -> Text {
        guard let text = T.chipDetail(chip, workout: workout), !text.isEmpty else { return Text("") }
        return Text(C.detailSeparator + text).font(.caption).foregroundStyle(BrandColors.dim)
    }
}
