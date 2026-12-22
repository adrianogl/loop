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
        .background(data.isToday ? BrandColors.track : Color.clear)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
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
        }
    }

    @ViewBuilder
    private var load: some View {
        switch data.load {
        case .planned(let score):
            segments(score)
                .frame(maxWidth: C.loadWidth)
                .accessibilityHidden(false)
                .accessibilityElement()
                .accessibilityLabel(T.workoutLoad(score))
        case .done(let planned, let done):
            VStack(alignment: .leading, spacing: 0) {
                if let planned { comparedLoad(planned, format: C.plannedLoadFormat, isPlanned: true) }
                if let done { comparedLoad(done, format: C.doneLoadFormat) }
            }
        case nil:
            EmptyView()
        }
    }

    private func comparedLoad(_ score: Int, format: String, isPlanned: Bool = false) -> some View {
        HStack(spacing: C.loadLabelSpacing) {
            segments(score, isPlanned: isPlanned).frame(width: C.comparedLoadWidth)
            Text(String(format: format, score)).font(.caption2).foregroundStyle(BrandColors.dim).monospacedDigit().fixedSize()
        }
    }

    private func segments(_ score: Int, isPlanned: Bool = false) -> some View {
        TrainerDifficultySegments(
            score: score, color: BrandColors.text.opacity(isPlanned ? TrainerDifficultyConstants.plannedOpacity : 1),
            height: C.loadHeight, spacing: C.loadSegmentSpacing
        )
    }
}
