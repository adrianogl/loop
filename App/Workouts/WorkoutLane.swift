import GarminAPI
import SwiftUI
import LoopCore

struct WorkoutLane: View {
    let row: WorkoutRowData
    var isSelected = false
    var hasChat = false
    var isNew = false

    private typealias C = WorkoutLaneConstants

    var body: some View {
        HStack(alignment: .center, spacing: C.spacing) {
            WorkoutLaneDay(iso: row.dayIso)
            VStack(alignment: .leading, spacing: C.lineSpacing) {
                HStack(spacing: C.chipSpacing) {
                    Text(WorkoutLaneText.title(row)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).lineLimit(1)
                    WorkoutKindMark(isStrength: row.isStrength)
                    chips
                }
                if let metrics = WorkoutLaneText.metrics(row) {
                    Text(metrics).font(.caption).foregroundStyle(BrandColors.dim).monospacedDigit().lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .padding(.horizontal, C.horizontalPadding)
        .frame(minHeight: C.minHeight)
        .background {
            RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous)
                .fill(isSelected ? BrandColors.track : Color.clear)
                .padding(.horizontal, -C.selectionOutset)
        }
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var chips: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: C.chipSpacing) { ForEach(WorkoutLaneText.chips(row, isNew: isNew), id: \.self) { DSChip(text: $0) } }
            HStack(spacing: C.chipSpacing) { ForEach(WorkoutLaneText.chips(row, isNew: isNew).prefix(1), id: \.self) { DSChip(text: $0) } }
            EmptyView()
        }
    }

    @ViewBuilder
    private var trailing: some View {
        HStack(spacing: C.chipSpacing) {
            if hasChat {
                Image(systemName: C.chatSymbol).font(.caption.weight(.bold)).foregroundStyle(BrandColors.dim)
                    .accessibilityLabel(WorkoutChatConstants.hasChat)
            }
            if let score = row.score, score >= ScoreConstants.perfectScore {
                ScoreInline(value: score)
            } else if let score = row.score {
                Text("\(score)").font(BrandFonts.number(C.scoreSize)).foregroundStyle(ScoreBadge.textColor(for: score))
            } else if row.scorePending {
                ScoreLoadingInline()
            } else if row.isFreeRun {
                DSChip(text: FreeRunConstants.chip)
            } else {
                CardLinkChevron()
            }
        }
    }
}

struct WorkoutLaneDay: View {
    let iso: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Day(iso: iso).map(TrainerText.weekdayShort) ?? "").font(.caption)
            Text(Day(iso: iso).map { "\($0.day)" } ?? "").font(.caption)
        }
        .foregroundStyle(BrandColors.dim)
        .frame(width: WorkoutLaneConstants.dayWidth, alignment: .leading)
    }
}

struct PlannedLane: View {
    let item: WorkoutPlannedItem
    let isToday: Bool
    var isSelected = false
    var fallback: PaceBand?

    private typealias C = WorkoutLaneConstants

    var body: some View {
        HStack(alignment: .center, spacing: C.spacing) {
            WorkoutLaneDay(iso: item.day)
            VStack(alignment: .leading, spacing: C.lineSpacing) {
                HStack(spacing: C.chipSpacing) {
                    Text(WorkoutLaneText.plannedTitle(item)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).lineLimit(1)
                    if item.hasRun { WorkoutKindMark(isStrength: false, isPlanned: true) }
                    if item.hasStrength { WorkoutKindMark(isStrength: true, isPlanned: true) }
                }
                if let detail = WorkoutLaneText.plannedDetail(item, fallback: fallback) {
                    Text(detail).font(.caption).foregroundStyle(BrandColors.dim).monospacedDigit().lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isToday {
                Text(WorkoutConstants.plannedToday).font(.caption.weight(.semibold)).foregroundStyle(BrandColors.accent)
            }
            CardLinkChevron()
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .padding(.horizontal, C.horizontalPadding)
        .frame(minHeight: C.minHeight)
        .background {
            RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous)
                .fill(isSelected ? BrandColors.track : Color.clear)
                .padding(.horizontal, -C.selectionOutset)
        }
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
