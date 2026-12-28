import SwiftUI

struct TrainerWeekStrengthLane: View {
    let data: TrainerWeekStrengthLaneData
    var isSelected: Bool?
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = TrainerWeekBoardConstants
    private typealias T = TrainerWeekBoardText

    var body: some View {
        HStack(alignment: .center, spacing: C.spacing) {
            date
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSLaneConstants.detailSpacing))
                : AnyLayout(HStackLayout(alignment: .center, spacing: C.spacing))
            layout {
                HStack(spacing: DSSpacing.s2) {
                    StrengthMarkShape()
                        .fill(BrandColors.strength)
                        .frame(width: C.strengthMarkSize.width, height: C.strengthMarkSize.height)
                    Text(data.name).font(.subheadline).foregroundStyle(BrandColors.text).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: DSSpacing.s2) {
                    if data.isDone, !hasMarkColumn { mark }
                    if let time = data.time { Text(time).font(.caption).foregroundStyle(BrandColors.dim).monospacedDigit() }
                }
                .fixedSize()
            }
            if hasMarkColumn { mark.opacity(data.isDone ? 1 : 0).frame(minWidth: C.markWidth, alignment: .trailing) }
        }
        .padding(.vertical, DSSpacing.tight)
        .frame(minHeight: C.rowHeight)
        .weekLaneSurface(isHighlighted: isSelected == true, hidesTopLine: data.hidesTopLine)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(T.strengthLabel(data))
        .accessibilityAddTraits(isSelected == true ? .isSelected : [])
    }

    private var hasMarkColumn: Bool { isSelected == nil && !typeSize.isAccessibilitySize }

    private var mark: some View {
        Text(T.doneMark).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).fixedSize()
    }

    @ViewBuilder
    private var date: some View {
        if let day = data.day {
            TrainerWeekLaneDate(day: day, isToday: data.isToday)
        } else {
            Color.clear.frame(width: C.dayWidth, height: 1)
        }
    }
}
