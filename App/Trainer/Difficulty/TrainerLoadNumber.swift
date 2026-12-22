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

    private typealias C = TrainerDifficultyConstants

    var body: some View {
        HStack(spacing: DSSpacing.s4) {
            TrainerLoadNumber(score: difficulty.plannedScore, caption: TrainerDifficultyText.loadCaption(difficulty.plannedIntensity))
            TrainerDifficultySegments(score: difficulty.plannedScore, color: BrandColors.accentFill, height: C.loadBarHeight, emptyColor: BrandColors.track)
        }
    }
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
