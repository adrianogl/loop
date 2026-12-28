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

    private typealias C = TrainerDifficultyConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            TrainerLoadNumber(
                score: difficulty.doneScore ?? difficulty.plannedScore,
                caption: TrainerDifficultyText.loadCaption(difficulty.doneIntensity ?? difficulty.plannedIntensity)
            )
            VStack(alignment: .leading, spacing: DSSpacing.tight) {
                if let done = difficulty.doneScore {
                    row(C.doneLoadLabel, score: done, opacity: 1)
                }
                row(C.plannedLoadLabel, score: difficulty.plannedScore, opacity: C.plannedOpacity)
            }
            if let note = TrainerDifficultyText.doneNote(difficulty) {
                Text(note).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ label: String, score: Int, opacity: Double) -> some View {
        HStack(spacing: DSSpacing.s2) {
            Text(label).font(.caption).foregroundStyle(BrandColors.dim).fixedSize().frame(minWidth: C.rowLabelWidth, alignment: .leading)
            TrainerDifficultySegments(
                score: score, color: BrandColors.accentFill.opacity(opacity), height: C.compactBarHeight, spacing: C.compactBarSpacing, emptyColor: BrandColors.track
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(TrainerDifficultyText.loadAccessibility(score, caption: label))
    }
}
