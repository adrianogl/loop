import Insights
import SwiftUI

struct TrainerLoadNumber: View {
    let score: Int
    let caption: String

    private typealias C = TrainerDifficultyConstants

    var body: some View {
        HStack(alignment: .center, spacing: DSSpacing.tight) {
            Text("\(score)").font(BrandFonts.number(C.loadNumberSize)).foregroundStyle(BrandColors.text)
            VStack(alignment: .leading, spacing: 0) {
                Text(C.outOf).font(BrandFonts.number(C.loadOutOfSize)).foregroundStyle(BrandColors.dim)
                Text(caption).font(.footnote).foregroundStyle(BrandColors.text)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(TrainerDifficultyText.loadAccessibility(score, caption: caption))
    }
}

struct TrainerPlannedLoad: View {
    let difficulty: TrainerWorkoutDifficulty
    var zone: Int?

    private typealias C = TrainerDifficultyConstants

    var body: some View {
        let layout = zone == nil ? AnyLayout(HStackLayout(spacing: DSSpacing.s4)) : AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.tight))
        layout {
            VStack(alignment: .leading, spacing: 0) {
                (Text("\(difficulty.plannedScore)").foregroundStyle(BrandColors.text) + Text(C.outOf).foregroundStyle(BrandColors.dim))
                    .font(BrandFonts.number(DSStatConstants.largeSize))
                Text(caption).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            .fixedSize()
            .frame(minWidth: C.plannedLoadWidth, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(TrainerDifficultyText.loadAccessibility(difficulty.plannedScore, caption: caption))
            TrainerDifficultySegments(score: difficulty.plannedScore, color: zone.map { TrainerWeekBoardText.loadColor(zone: $0) } ?? BrandColors.accentFill, height: zone == nil ? C.loadBarHeight : C.compactBarHeight, emptyColor: BrandColors.track)
        }
    }

    private var caption: String { TrainerDifficultyText.plannedLoadCaption(difficulty.plannedIntensity) }
}

struct TrainerDoneLoad: View {
    let difficulty: TrainerWorkoutDifficulty
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = TrainerDifficultyConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            TrainerLoadNumber(score: difficulty.doneScore ?? difficulty.plannedScore, caption: C.loadCaption)
            if typeSize > .xLarge { stacked } else { grid }
            if let note = TrainerDifficultyText.doneNote(difficulty) {
                Text(note).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var rows: [TrainerDoneLoadRow] { TrainerDifficultyText.doneRows(difficulty) }

    private var grid: some View {
        Grid(alignment: .leading, horizontalSpacing: DSSpacing.s2, verticalSpacing: DSSpacing.tight) {
            ForEach(rows, id: \.label) { row in
                GridRow {
                    label(row)
                    bar(row)
                    detail(row)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.spoken)
            }
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            ForEach(rows, id: \.label) { row in
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: DSSpacing.s2) { label(row); detail(row) }
                        VStack(alignment: .leading, spacing: 0) { label(row); detail(row) }
                    }
                    bar(row)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.spoken)
            }
        }
    }

    private func label(_ row: TrainerDoneLoadRow) -> some View {
        Text(row.label).font(.caption).foregroundStyle(BrandColors.dim).fixedSize()
    }

    private func detail(_ row: TrainerDoneLoadRow) -> some View {
        Text(row.detail)
            .font(.caption.weight(row.isDone ? .semibold : .regular))
            .foregroundStyle(row.isDone ? BrandColors.text : BrandColors.dim)
            .monospacedDigit()
            .fixedSize()
    }

    private func bar(_ row: TrainerDoneLoadRow) -> some View {
        TrainerDifficultySegments(
            score: row.score, color: BrandColors.accentFill.opacity(row.isDone ? 1 : C.plannedOpacity), height: C.compactBarHeight, spacing: C.compactBarSpacing,
            emptyColor: BrandColors.track
        )
    }
}
