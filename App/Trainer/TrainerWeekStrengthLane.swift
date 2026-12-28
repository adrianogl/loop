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
                VStack(alignment: .leading, spacing: C.loadSpacing) {
                    Text(data.name).font(.subheadline).foregroundStyle(BrandColors.text).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let sets = data.sets { series(sets) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 0) {
                    HStack(spacing: DSSpacing.s2) {
                        if data.isDone, !hasMarkColumn { mark }
                        if let time = data.time { duration(time) }
                    }
                    if let heartRate = data.heartRate {
                        Text(heartRate).font(.caption).foregroundStyle(BrandColors.dim).monospacedDigit()
                    }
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

    @ViewBuilder
    private func series(_ sets: TrainerWeekStrengthSets) -> some View {
        if !sets.setsByExercise.isEmpty {
            TrainerWeekStrengthBar(sets: sets)
                .fill(BrandColors.strength.opacity(data.isDone || isSelected == true ? 1 : C.loadPlannedOpacity))
                .frame(maxWidth: C.loadWidth)
                .frame(height: C.loadHeight)
        }
        TrainerWeekStrengthText.caption(sets).font(.caption).monospacedDigit().multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func duration(_ time: String) -> some View {
        let parts = TrainerWeekStrengthText.timeParts(time)
        return HStack(alignment: .firstTextBaseline, spacing: C.unitSpacing) {
            Text(parts.number)
                .font(typeSize.isAccessibilitySize ? .subheadline.weight(.semibold) : BrandFonts.number(DSLaneConstants.valueSize))
                .foregroundStyle(BrandColors.text)
            if let unit = parts.unit { Text(unit).font(.caption).foregroundStyle(BrandColors.dim) }
        }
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
