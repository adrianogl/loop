import LoopCore
import SwiftUI

struct TrainerWeekLane: View {
    let data: TrainerWeekLaneData

    private typealias C = TrainerWeekBoardConstants
    private typealias T = TrainerWeekBoardText

    var body: some View {
        HStack(alignment: .center, spacing: C.spacing) {
            date
            VStack(alignment: .leading, spacing: C.loadSpacing) {
                data.title.font(.subheadline).lineLimit(2)
                load
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            distance
            Text(data.status?.text ?? "")
                .font(data.status?.isSymbol == true ? .subheadline.weight(.semibold) : .caption.weight(.semibold))
                .foregroundStyle(data.status.map { T.color($0.tone) } ?? BrandColors.text)
                .fixedSize()
                .frame(minWidth: C.statusWidth, alignment: .trailing)
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .padding(.horizontal, DSLaneConstants.horizontalPadding)
        .frame(minHeight: C.rowHeight)
        .background {
            if data.isToday {
                RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous)
                    .fill(BrandColors.track)
                    .padding(.horizontal, -C.todayOutset)
            }
        }
        .overlay(alignment: .top) {
            if !data.isToday && !data.hidesTopLine { Rectangle().fill(BrandColors.line).frame(height: 1) }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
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
            VStack(alignment: .trailing, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: C.unitSpacing) {
                    Text(TrainerText.kilometersNumber(meters)).font(BrandFonts.number(DSLaneConstants.valueSize)).foregroundStyle(BrandColors.text)
                    Text(C.kilometerUnit).font(.caption).foregroundStyle(BrandColors.dim)
                }
                if let time = data.time {
                    Text(time).font(.caption).foregroundStyle(BrandColors.dim).monospacedDigit()
                }
            }
            .fixedSize()
            .frame(minWidth: C.distanceWidth, alignment: .trailing)
        }
    }

    @ViewBuilder
    private var load: some View {
        if let load = data.load {
            VStack(alignment: .leading, spacing: C.loadBarSpacing) {
                switch load {
                case .planned(let score):
                    bar(score)
                case .done(let planned, let done):
                    if let planned { bar(planned, isPlanned: true) }
                    if let done { bar(done) }
                }
            }
            .frame(maxWidth: C.loadWidth)
            T.loadCaption(load, zone: data.zone)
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
