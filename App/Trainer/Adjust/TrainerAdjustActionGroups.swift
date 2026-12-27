import Insights
import SwiftUI

struct TrainerAdjustActionGroups<Expanded: View>: View {
    let selected: TrainerAdjustChip?
    let day: TrainerAdjustDayCell?
    let isLightWeek: Bool
    let endWeekHint: String?
    let onSelect: (TrainerAdjustChip) -> Void
    @ViewBuilder var expanded: Expanded

    private typealias C = TrainerAdjustConstants
    private typealias T = TrainerAdjustText

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let day {
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                    DSSectionTitle(T.workoutTitle(day))
                    if day.isMissed { Text(T.missedMark).font(.caption).foregroundStyle(BrandColors.dim) }
                }
                .padding(.bottom, DSLaneConstants.groupLabelBottom)
            }
            ForEach(groups, id: \.self) { group in
                DSLaneGroup(title: group == .week ? T.weekGroup : nil, first: day == nil) {
                    ForEach(chips(group), id: \.self) { chip in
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

    private var groups: [TrainerAdjustGroup] { day == nil ? [.week] : TrainerAdjustGroup.allCases }

    private func chips(_ group: TrainerAdjustGroup) -> [TrainerAdjustChip] {
        (C.groups[group] ?? []).filter { chip in
            switch chip {
            case .editWorkout: day?.isEditable == true
            case .endWeek: endWeekHint != nil
            default: true
            }
        }
    }

    private func title(_ chip: TrainerAdjustChip) -> String {
        chip == .lighterWeek && isLightWeek ? T.unmarkLight : T.chip(chip)
    }

    private func lane(_ chip: TrainerAdjustChip) -> some View {
        let isSelected = chip == selected
        return Button { onSelect(chip) } label: {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(title(chip)).font(.subheadline.weight(isSelected ? .bold : .regular)).foregroundStyle(BrandColors.text)
                    if chip == .endWeek, let endWeekHint { Text(endWeekHint).font(.caption).foregroundStyle(BrandColors.dim) }
                }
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
}
