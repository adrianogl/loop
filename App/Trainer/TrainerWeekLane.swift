import LoopCore
import SwiftUI

struct TrainerWeekLane: View {
    let data: TrainerWeekLaneData
    var isSelected: Bool?

    private typealias C = TrainerWeekBoardConstants
    private typealias T = TrainerWeekBoardText

    var body: some View {
        Group {
            if data.isRest { rest } else { run }
        }
        .frame(minHeight: data.isRest ? C.restRowHeight : C.rowHeight)
        .background {
            if isHighlighted {
                RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous)
                    .fill(BrandColors.track)
                    .padding(.horizontal, -C.todayOutset)
            }
        }
        .overlay(alignment: .top) {
            if !isHighlighted && !data.hidesTopLine { Rectangle().fill(BrandColors.line).frame(height: 1) }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected == true ? .isSelected : [])
    }

    private var isHighlighted: Bool { isSelected ?? data.isToday }

    private var isInPane: Bool { isSelected != nil }

    private var mark: some View {
        Text(data.mark ?? "").font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).fixedSize()
    }

    private var run: some View {
        HStack(alignment: .center, spacing: C.spacing) {
            date
            VStack(alignment: .leading, spacing: C.loadSpacing) {
                data.title.font(.subheadline).lineLimit(2)
                load
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 0) {
                HStack(spacing: DSSpacing.s2) {
                    if isInPane, data.mark != nil { mark }
                    distance
                }
                if let detail = data.detail {
                    Text(detail.text)
                        .font(.caption)
                        .foregroundStyle(T.color(detail.tone))
                        .monospacedDigit()
                }
            }
            .fixedSize()
            .frame(minWidth: C.distanceWidth, alignment: .trailing)
            if !isInPane { mark.frame(minWidth: C.markWidth, alignment: .trailing) }
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
    }

    private var rest: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text("\(TrainerText.weekdayShort(data.day)) \(data.day.day)")
                .font(.caption.weight(data.isToday ? .semibold : .regular))
                .foregroundStyle(data.isToday ? BrandColors.accent : BrandColors.dim)
                .monospacedDigit()
            data.title.font(.footnote)
            Spacer(minLength: DSSpacing.s2)
            if let mark = data.mark { Text(mark).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text) }
        }
        .padding(.vertical, DSSpacing.tight)
    }

    private var date: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(TrainerText.weekdayShort(data.day)).font(.subheadline.weight(data.isToday ? .semibold : .regular))
            Text("\(data.day.day)").font(.caption.weight(data.isToday ? .semibold : .regular)).monospacedDigit()
        }
        .foregroundStyle(data.isToday ? BrandColors.accent : BrandColors.dim)
        .frame(width: C.dayWidth, alignment: .leading)
    }

    @ViewBuilder
    private var distance: some View {
        if let meters = data.meters {
            HStack(alignment: .firstTextBaseline, spacing: C.unitSpacing) {
                Text(TrainerText.kilometersNumber(meters))
                    .font(BrandFonts.number(DSLaneConstants.valueSize))
                    .foregroundStyle(data.isDistancePending ? BrandColors.dim : BrandColors.text)
                Text(C.kilometerUnit).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
    }

    @ViewBuilder
    private var load: some View {
        if let load = data.load {
            VStack(alignment: .leading, spacing: C.loadBarSpacing) {
                switch load {
                case .planned(let score):
                    bar(score, isPlanned: isSelected != true)
                case .missed:
                    bar(0)
                case .done(let planned, let done):
                    if let planned { bar(planned, isPlanned: true) }
                    if let done { bar(done) }
                }
            }
            .frame(maxWidth: C.loadWidth)
            T.loadCaption(load, zone: data.zone, intensity: data.intensity)
                .font(.caption)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func bar(_ score: Int, isPlanned: Bool = false) -> some View {
        TrainerDifficultySegments(
            score: score, color: T.loadColor(zone: data.zone).opacity(isPlanned ? C.loadPlannedOpacity : 1),
            height: C.loadHeight, spacing: C.loadSegmentSpacing, emptyColor: BrandColors.text.opacity(C.loadEmptyOpacity)
        )
    }
}
